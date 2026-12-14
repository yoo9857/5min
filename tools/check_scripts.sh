#!/usr/bin/env bash
# 모든 GDScript 를 엄격 경고 설정으로 컴파일 검사. 사용: tools/check_scripts.sh <godot 실행 파일>
G="${1:-godot}"
fail=0
for f in $(find core game tools tests -name "*.gd" | sort); do
  out=$(timeout 60 "$G" --headless --path . --check-only --script "res://$f" 2>&1 | grep -E "SCRIPT ERROR|Parse Error" -A1 | grep -v "^--$"     | grep -vE "Identifier not found: (GameLog|Events|GameDB|Router|Profile|DevReload|Sfx|Backend)|Failed to compile depended scripts"     | grep -A1 "SCRIPT ERROR" | grep -v "^--$")
  if [ -n "$out" ]; then echo "$out"; fail=1; fi
done
[ $fail -eq 0 ] && echo "스크립트 검사 통과"
exit $fail
