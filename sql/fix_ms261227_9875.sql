-- MS-261227-9875 자동 완료를 마사지사 취소로 정정 (2026-12-28 사용자 승인). 시술·결제 없음
-- 트리거(알림·마사지사 제재·보상)는 끄고 이 줄만 바꾼다.
-- 적용: docker exec -i massa-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 -1 < sql/fix_ms261227_9875.sql
set local session_replication_role = replica;
update bookings
   set status = 'cancelled',
       auto_completed = false,
       completed_at = null,
       cancelled_at = '2026-12-27 03:53:00+00',
       cancelled_by = 'provider',
       cancel_reason = 'k làm hủy giúp em (채팅 10:53, 2026-12-28 관리자 정정: 자동 완료 오처리)'
 where booking_no = 'MS-261227-9875' and status = 'completed' and auto_completed;
select booking_no, status, auto_completed, cancelled_by, completed_at from bookings where booking_no = 'MS-261227-9875';
