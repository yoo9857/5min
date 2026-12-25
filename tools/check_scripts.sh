#!/usr/bin/env bash
# 모든 GDScript 를 엄격 경고 설정으로 컴파일 검사 (tests/compile_all.gd, 약 10초). 사용: tools/check_scripts.sh <godot 실행 파일>
timeout 180 "${1:-godot}" --headless --path . res://tests/compile_all.tscn 2>&1 | grep -aE "^(✗|    [^ ]|스크립트 검사)"
code=${PIPESTATUS[0]}
[ "$code" -eq 0 ] && echo "스크립트 검사 통과"
exit "$code"
