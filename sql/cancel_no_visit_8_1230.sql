-- 출발만 누른 5건과 11/18 20:42 에 한꺼번에 완료된 3건을 취소로 정정 (2026-12-30 사용자 승인)
-- 알림·제재·보상 트리거는 끄고, provider_waived 라 손님·마사지사 벌점에 세지 않는다.
-- 적용: docker exec -i massa-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 -1 < sql/cancel_no_visit_8_1230.sql
set local session_replication_role = replica;
do $$ declare n int; begin
  update bookings
     set status = 'cancelled', auto_completed = false, completed_at = null, cancelled_at = now(),
         cancelled_by = 'provider_waived', cancel_reason = '관리자 정정: 실제 방문 없이 완료 처리됨 (2026-12-30)'
   where status = 'completed'
     and booking_no in ('MS-261118-3988','MS-261124-1208','MS-261210-3186','MS-261213-7262','MS-261218-7080',
                        'MS-261118-8053','MS-261117-8166','MS-261118-3986');
  get diagnostics n = row_count;
  if n <> 8 then raise exception '대상이 8건이 아니다: %', n; end if;
end $$;