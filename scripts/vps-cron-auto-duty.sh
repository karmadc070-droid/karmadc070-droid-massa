#!/bin/sh
# 마사지사 자동 출퇴근(apply_auto_duty)을 5분마다 돌리는 crontab 줄을 한 번만 더하는 스크립트 (2026-12-27)
LINE='*/5 * * * * docker exec massa-db psql -U postgres -d postgres -Atc "select now(), public.apply_auto_duty()" >> /var/log/massa_auto_duty.log 2>&1'
if crontab -l 2>/dev/null | grep -q 'apply_auto_duty'; then
  echo 'already'
else
  crontab -l > /root/crontab.bak.$(date +%Y%m%d%H%M)
  { crontab -l; echo '# massa 마사지사 자동 출퇴근 — 하노이 시각 기준, 5분마다 (2026-12-27 사용자 요청)'; echo "$LINE"; } | crontab -
  echo 'added'
fi
crontab -l | grep -A0 apply_auto_duty
