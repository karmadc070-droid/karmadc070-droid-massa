-- 방문 없이 자동 완료된 예약 34건(출발 기록 없음)을 취소로 정정 (2026-12-30 사용자 결정: "1번 34건은 취소하고")
-- 트리거(알림·제재·보상)는 끈다. cancelled_by='provider_waived' 는 손님·마사지사 벌점 어느 쪽에도 세지 않는다. 후기는 남긴다.
-- 적용: docker exec -i massa-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 -1 < sql/cancel_auto_completed_1230.sql
set local session_replication_role = replica;
create temp table t34 on commit drop as
select b.id from bookings b
 where b.status = 'completed' and b.auto_completed
   and not exists (select 1 from notifications n where n.booking_id = b.id and n.kind = 'booking_on_the_way');
do $$ begin if (select count(*) from t34) <> 34 then raise exception '대상이 34건이 아니다: %', (select count(*) from t34); end if; end $$;
update bookings b
   set status = 'cancelled', auto_completed = false, completed_at = null, cancelled_at = now(),
       cancelled_by = 'provider_waived', cancel_reason = '관리자 정정: 실제 방문 없이 자동 완료됨 (2026-12-30)'
  from t34 where t34.id = b.id;