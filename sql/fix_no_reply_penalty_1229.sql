-- 12/28 밤 답 없는 손님 때문에 Hằng·Smile 에게 붙은 취소 벌점 정정 (2026-12-29 사용자 승인). 알림은 보내지 않는다
set local session_replication_role = replica;
update bookings set cancelled_by = 'no_reply' where booking_no = 'MS-261228-5863' and cancelled_by = 'provider';
set local session_replication_role = origin;
select display_name, public.apply_provider_penalty(id, false) from providers where display_name in ('Hằng', 'Smile');
select 'customer', public.apply_customer_penalty(customer_id) from bookings where booking_no = 'MS-261228-5863';
