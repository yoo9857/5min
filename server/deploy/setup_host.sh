#!/usr/bin/env bash
# 서버(Ubuntu) 기본 설정 — 몇 번을 돌려도 같은 결과. 새 서버를 만들거나 설정이 의심스러우면 다시 돌린다.
#   bash tools/server.sh setup   (= 서버에서 bash /opt/5min/server/deploy/setup_host.sh)
# 무엇을 하는지는 docs/SERVER_OPS.md "서버 기본 설정".
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "root 로"; exit 1; }
export DEBIAN_FRONTEND=noninteractive
step() { echo "· $*"; }

step "이름 · 시간대 (로그는 UTC)"
hostnamectl set-hostname 5min
timedatectl set-timezone UTC

step "SSH: 키로만 로그인 (비밀번호는 Linode LISH 콘솔 비상용)"
cat > /etc/ssh/sshd_config.d/10-5min.conf <<'EOF'
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
MaxAuthTries 3
X11Forwarding no
EOF
sshd -t && systemctl reload ssh

step "swap 2GB (메모리 2GB 서버에서 빌드 · 순간 부하 대비)"
if ! swapon --show | grep -q /swapfile; then
	fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap -q /swapfile && swapon /swapfile
	grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi
echo 'vm.swappiness=10' > /etc/sysctl.d/99-5min.conf && sysctl -q --system

step "패키지 · 자동 보안 업데이트 (재부팅은 사람이: 'bash tools/server.sh status' 에 표시)"
apt-get update -qq
apt-get install -y -qq unattended-upgrades git curl jq >/dev/null
systemctl enable --now unattended-upgrades >/dev/null

step "Docker"
command -v docker >/dev/null || curl -fsSL https://get.docker.com | sh >/dev/null
systemctl enable --now docker >/dev/null

step "시스템 로그 크기 제한"
mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nSystemMaxUse=300M\n' > /etc/systemd/journald.conf.d/5min.conf
systemctl restart systemd-journald

step "정기 작업 (cron, 시각은 UTC — 한국 · 일본 새벽에): 매일 백업 03:15 KST · 복원 시험 월 04:00 KST · 5분마다 상태 점검 · Docker 정리 월 04:30 KST"
cat > /etc/cron.d/5min <<'EOF'
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
15 18 * * * root /opt/5min/server/deploy/backup.sh >> /var/log/5min-backup.log 2>&1
0 19 * * 0 root /opt/5min/server/deploy/restore_test.sh >> /var/log/5min-backup.log 2>&1
*/5 * * * * root /opt/5min/server/deploy/watch.sh >> /var/log/5min-watch.log 2>&1
30 19 * * 0 root docker image prune -af --filter "until=168h" --filter "label!=keep=5min" >/dev/null 2>&1; docker builder prune -af --filter "until=168h" >/dev/null 2>&1
EOF
chmod 644 /etc/cron.d/5min
cat > /etc/logrotate.d/5min <<'EOF'
/var/log/5min-*.log {
	weekly
	rotate 8
	compress
	missingok
	notifempty
}
EOF
# 웹 서버 접속 기록 (IP · 시각 · 요청): 날마다 잘라 90일(3개월)만 둔다 — 개인정보 처리방침 2번 "접속 기록 3개월". Caddy 가 열어 둔 채라 copytruncate
mkdir -p /var/log/5min/caddy && chmod 750 /var/log/5min/caddy
cat > /etc/logrotate.d/5min-access <<'EOF'
/var/log/5min/caddy/*.log {
	daily
	rotate 90
	maxage 90
	compress
	delaycompress
	copytruncate
	missingok
	notifempty
}
EOF
mkdir -p /var/backups/5min && chmod 700 /var/backups/5min
echo "끝"
