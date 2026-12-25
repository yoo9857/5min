#!/usr/bin/env bash
# CI 에서 명령을 돌리고, 실패하면 그 까닭을 검사 결과 화면(annotation)에 바로 보인다: tools/ci_say.sh <명령…>
log=$(mktemp)
"$@" > >(tee "$log") 2>&1; code=$?
sleep 0.2
if [ "$code" != 0 ]; then
	picked=$(grep -nE "^ *not ok|✗|실패|FAIL|ERROR|[Ee]rror:|오류" "$log" | head -25)
	{ echo "$picked"; echo "--- 끝부분"; tail -25 "$log"; } | cut -c1-300 | awk '{printf "%s%%0A", $0}' | sed "s/^/::error::종료 코드 $code%0A/"
	echo
fi
exit "$code"
