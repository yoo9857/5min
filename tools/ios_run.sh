#!/usr/bin/env bash
# 연결된 아이폰에 게임을 빌드해서 설치 · 실행한다. 사용: bash tools/ios_run.sh [godot 실행 파일] [팀 ID] [--debug] [--spikes] [--pay] | --store | --beta | --open
# 기본은 스토어에 올릴 것과 같은 출시 빌드(느린지 볼 때는 이것으로). --debug = 끊김 기록기 · PerfLab 이 붙는 디버그 빌드 (스크립트가 훨씬 느리다).
# --store = 폰 대신 App Store 에 올릴 파일을 만든다 → build/ios_store/5min.ipa (Xcode 의 Transporter 나 Organizer 로 올린다). 빌드 번호는 커밋 수라 올릴 때마다 커진다.
# --beta = 그 파일을 TestFlight 로 바로 올린다. 팀 안의 사람만 받는 판으로 올려 (testFlightInternalTestingOnly) 실수로 심사에 내지 못한다. App Store Connect 에 앱이 있어야 한다.
# --open = --beta 와 같지만 바깥 사람에게도 열 수 있고 심사에도 낼 수 있는 판 (여는 일 · 심사에 내는 일은 tools/appstore.py beta).
# --horde = --spikes 에 더해, 켜자마자 무한 모드에서 마물 100 · 150 · 220 마리의 빠르기를 스스로 잰다 (game.log 의 [Horde] 줄, 약 1분 반).
#   막는 것이 남아 있으면 (python tools/release_check.py ios) 알려 주고 계속한다: 만들어지는지 보는 데도 쓴다.
# --pay = 진짜 App Store 결제 창 (샌드박스). App Store Connect 에 상품이 있어야 뜬다.
# --spikes = 출시 빌드에 끊김 기록기만 붙인다 (폰의 Documents/logs/game.log 에 [Spike] 줄).
# 처음 설치한 상태로 보려면 폰에서 앱을 지우고 돌린다. devicectl 의 --remove-existing-content 로 한 폴더만 비우려 하지 않는다: 앱의 저장(손님 계정까지)이 통째로 지워졌다 (2026-12-27)
# 셰이더는 내보낼 때 굽는다 (addons/five_sign_in/shader_book.gd): 화면 있는 Godot 과 Metal 도구가 필요하다 → 없으면 xcodebuild -downloadComponent MetalToolchain
# 준비: Xcode 에 Apple ID 로그인, 아이폰을 케이블로 연결 + 신뢰 + 개발자 모드.
# 팀 ID 를 안 주면 Xcode 에 로그인한 계정에서 찾는다. 결과물은 build/ios* (git 제외).
set -euo pipefail
KIND=release CONFIG=Release TAGS=server STORE="" BETA="" OPEN=""
ARGS=()
for a in "$@"; do
  case "$a" in
    --debug) KIND=debug CONFIG=Debug ;;
    --spikes) TAGS=$TAGS,spikes ;;
    --horde) TAGS=$TAGS,spikes; HORDE=100,150,220 ;;
    --pay) TAGS=$TAGS,pay ;;
    --store) STORE=1 ;;
    --beta) STORE=1 BETA=1 ;;
    --open) STORE=1 BETA=1 OPEN=1 ;;
    *) ARGS+=("$a") ;;
  esac
done
G="${ARGS[0]:-godot}"
TEAM="${ARGS[1]:-}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
BUNDLE=$(sed -n 's/^application\/bundle_identifier="\(.*\)"/\1/p' export_presets.cfg)

if [ -z "$TEAM" ]; then
  TEAM=$(defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier 2>/dev/null | grep -oE 'teamID = [A-Z0-9]{10}' | head -1 | awk '{print $3}' || true)
fi
if [ -z "$TEAM" ]; then
  # 인증서 이름의 괄호 속 ID 는 개인 ID 다. 팀 ID 는 인증서 주체의 OU 에 있다.
  TEAM=$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null | grep -oE 'OU *= *[A-Z0-9]{10}' | grep -oE '[A-Z0-9]{10}$' || true)
fi
[ -n "$TEAM" ] || { echo "팀 ID 를 못 찾았다 → Xcode > Settings > Accounts 에서 Apple ID 로그인, 또는 두 번째 인자로 팀 ID"; exit 1; }

DEVICE=""
if [ -z "$STORE" ]; then
# 화면에 찍는 표는 Xcode 마다 모양이 달라진다 (27.3 은 번호가 UDID 로 바뀌어 못 찾았다) → JSON 으로 읽는다
FOUND=$(mktemp)
xcrun devicectl list devices --json-output "$FOUND" >/dev/null 2>&1 || true
DEVICE=$(python3 -c '
import json, sys
try:
    rows = json.load(open(sys.argv[1]))["result"]["devices"]
except (OSError, ValueError, KeyError):
    rows = []
phones = [r["hardwareProperties"] for r in rows if r.get("connectionProperties", {}).get("pairingState") == "paired"]
print(next((p["udid"] for p in phones if p.get("reality") == "physical" and p.get("platform") == "iOS"), ""))
' "$FOUND")
rm -f "$FOUND"
[ -n "$DEVICE" ] || { echo "연결된 아이폰이 없다 → 케이블 연결 · 잠금 해제 · '신뢰' · 개발자 모드"; exit 1; }
fi
echo "팀 $TEAM · 기기 $DEVICE · 앱 $BUNDLE · $KIND"
xcrun --sdk iphoneos metal --version >/dev/null 2>&1 || { echo "Metal 도구가 없다 → DEVELOPER_DIR=$DEVELOPER_DIR xcodebuild -downloadComponent MetalToolchain"; exit 1; }

# 1) Godot → Xcode 프로젝트 (팀 ID 는 이번 내보내기에만 넣고 설정 파일은 되돌린다)
rm -rf build/ios && mkdir -p build/ios
touch build/.gdignore   # 빌드 결과물(아이콘 png 등)을 Godot 이 가져오지 않게
cp export_presets.cfg build/export_presets.bak
trap 'mv build/export_presets.bak export_presets.cfg' EXIT
sed -i '' "s/app_store_team_id=\"[^\"]*\"/app_store_team_id=\"$TEAM\"/; s/export_project_only=false/export_project_only=true/; 1,/^custom_features=/s/^custom_features=.*/custom_features=\"$TAGS\"/" export_presets.cfg
"$G" --path . "--export-$KIND" "iOS" build/ios/5min.ipa > build/ios_export.log 2>&1 || true
grep -E "ERROR|셰이더 묶음" build/ios_export.log || true
! grep -q "SCRIPT ERROR" build/ios_export.log || { echo "내보내기 애드온이 깨졌다 (셰이더 · 앱 이름이 빠진 앱이 된다) → build/ios_export.log"; exit 1; }
[ -d build/ios/5min.xcodeproj ] || { echo "Godot 내보내기 실패"; exit 1; }
python3 tools/ios_trim.py build/ios/5min.pck
cp addons/five_sign_in/ios/store.swift build/ios/5min/dummy.swift   # 결제는 Swift 로만 된다. Godot 이 비워 둔 자리에 넣는다

if [ -n "$STORE" ]; then
  python3 tools/release_check.py ios | grep "^✗" || true
  rm -rf build/ios_store && mkdir -p build/ios_store
  cat > build/ios_store/options.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>$([ -n "$BETA" ] && echo upload || echo export)</string>
<key>testFlightInternalTestingOnly</key>$([ -n "$BETA" ] && [ -z "$OPEN" ] && echo "<true/>" || echo "<false/>")
<key>teamID</key><string>$TEAM</string>
<key>signingStyle</key><string>automatic</string>
<key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
  xcodebuild -project build/ios/5min.xcodeproj -scheme 5min -configuration Release -destination "generic/platform=iOS" \
    -archivePath build/ios_store/5min.xcarchive -derivedDataPath build/ios_dd -allowProvisioningUpdates \
    DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" PROVISIONING_PROFILE_SPECIFIER="" \
    CURRENT_PROJECT_VERSION="$(git rev-list --count HEAD)" archive 2>&1 | grep -E "error:|\*\* ARCHIVE" || true
  [ -d build/ios_store/5min.xcarchive ] || { echo "묶지 못했다 — 위 error 를 보라"; exit 1; }
  xcodebuild -exportArchive -archivePath build/ios_store/5min.xcarchive -exportOptionsPlist build/ios_store/options.plist \
    -exportPath build/ios_store -allowProvisioningUpdates > build/ios_store/export.log 2>&1 || true
  grep -E "error:|\*\* EXPORT|Upload succeeded|Uploaded" build/ios_store/export.log || true
  if [ -n "$BETA" ]; then
    grep -q "EXPORT SUCCEEDED" build/ios_store/export.log || { echo "올리지 못했다 → build/ios_store/export.log"; exit 1; }
    echo "TestFlight 에 올렸다: 버전 $(sed -n 's/^application\/short_version="\(.*\)"/\1/p' export_presets.cfg | head -1) ($(git rev-list --count HEAD)). Apple 이 처리하는 데 몇 분에서 한 시간쯤 걸린다"
    exit 0
  fi
  ls build/ios_store/*.ipa >/dev/null 2>&1 || { echo "출시용으로 서명하지 못했다 — 위 error 를 보라"; exit 1; }
  ls -lh build/ios_store/*.ipa | awk '{ print "올릴 파일: " $NF " (" $5 ")" }'
  exit 0
fi

# 2) Xcode 빌드 (자동 서명 — 기기 등록 · 프로필을 Xcode 가 만든다)
xcodebuild -project build/ios/5min.xcodeproj -scheme 5min -configuration $CONFIG \
  -destination "id=$DEVICE" -derivedDataPath build/ios_dd -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" PROVISIONING_PROFILE_SPECIFIER="" \
  build 2>&1 | grep -E "error:|\*\* BUILD" || true
APP=build/ios_dd/Build/Products/$CONFIG-iphoneos/5min.app
[ -d "$APP" ] || { echo "Xcode 빌드 실패 — 위 error 를 보라"; exit 1; }

# 3) 설치 · 실행
xcrun devicectl device install app --device "$DEVICE" "$APP"
HORDE="${HORDE:-}"
xcrun devicectl device process launch --terminate-existing --environment-variables "{\"FIVE_HORDE\":\"$HORDE\"}" --device "$DEVICE" "$BUNDLE" \
  || echo "실행이 막히면 아이폰 설정 > 일반 > VPN 및 기기 관리 에서 개발자 앱을 신뢰한 뒤 아이콘을 누른다"
