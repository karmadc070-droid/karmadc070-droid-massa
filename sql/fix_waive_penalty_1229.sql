-- Quyên Quyên·Ánh Hồng 의 '손님 답 없음' 취소 벌점 면제 (2026-12-29 사용자 승인). 알림은 보내지 않고 손님 이력에도 넣지 않는다
-- cancelled_by='provider_waived' 는 마사지사 취소지만 벌점에서 뺀 것. sql/cancel_no_reply.sql 을 먼저 적용한다
set local session_replication_role = replica;
update bookings set cancelled_by = 'provider_waived'
 where booking_no in ('MS-261213-4279', 'MS-261216-4922', 'MS-261216-9739', 'MS-261218-8239', 'MS-261221-8948') and cancelled_by = 'provider';
set local session_replication_role = origin;
select display_name, public.apply_provider_penalty(id, false) from providers where display_name in ('Quyên Quyên', 'Ánh Hồng');
select pr.full_name, public.apply_customer_penalty(pr.id) from profiles pr
 where pr.id in (select customer_id from bookings where cancelled_by = 'provider_waived');