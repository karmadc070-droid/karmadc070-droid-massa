-- 자동 완료를 '도착(in_progress)'까지 누른 예약에만 적용한다 (2026-12-28 사용자 승인)
-- 수락·이동 중에서 멈춘 예약은 그대로 두고 관리자 화면에 '확인 필요'로 띄운다.
-- 적용: docker exec -i massa-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 -1 < sql/auto_complete_in_progress.sql
CREATE OR REPLACE FUNCTION public.complete_stale_bookings()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  cut timestamptz := now() - interval '2 hours';  -- 끝나는 시각 + 2시간 (2026-12-06, 전에는 1시간)
  n   integer;
begin
  update bookings b
     set status = 'completed',
         completed_at = now(),
         auto_completed = true
    from services s
   where s.id = b.service_id
     and b.status = 'in_progress'   -- 2026-12-28: 수락·이동 중은 제외 (마사지사가 도착을 누른 것만)
     and b.scheduled_at + make_interval(mins => coalesce(s.duration_min, 0)) < cut;
  get diagnostics n = row_count;
  return n;
end $function$;
