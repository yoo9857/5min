#!/usr/bin/env bash
# 네이티브 플러그인(native/android/sign_in: 로그인 FiveSignIn · 스토어 리뷰 창 FiveReview · 결제 FiveStore) 빌드 → addons/five_sign_in/bin/five_sign_in.aar (docs/SERVER.md "계정")
# gradle 은 PATH 의 것, 없으면 ~/.gradle/wrapper 에 받아 둔 것. JDK 는 JAVA_HOME (Android Studio 의 jbr 면 된다)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GRADLE="$(command -v gradle || ls -d "$HOME"/.gradle/wrapper/dists/gradle-*-bin/*/gradle-*/bin/gradle 2>/dev/null | sort -V | tail -1)"
[ -n "$GRADLE" ] || { echo "gradle 을 찾지 못함 (Android Studio 로 아무 프로젝트나 한 번 빌드하면 생긴다)"; exit 1; }
export ANDROID_HOME="${ANDROID_HOME:-${LOCALAPPDATA:-$HOME/AppData/Local}/Android/Sdk}"
cd "$ROOT/native/android/sign_in"
"$GRADLE" --quiet assembleRelease
mkdir -p "$ROOT/addons/five_sign_in/bin"
cp build/outputs/aar/*-release.aar "$ROOT/addons/five_sign_in/bin/five_sign_in.aar"
echo "→ addons/five_sign_in/bin/five_sign_in.aar"
