-- 손님 예약 제한 시험 (되돌림): 1건 제한, 묶음 허용, 지난 예약 통과, 탈퇴·재가입 이력 (2026-12-29)
create temp table t(k text, v text); grant all on t to authenticated;
create function pg_temp.mk(p_id uuid, p_sub text, p_phone text) returns void language plpgsql as $$
begin
  insert into auth.users(id, instance_id, aud, role, email, created_at, updated_at) values (p_id,'00000000-0000-0000-0000-000000000000','authenticated','authenticated', p_sub||'@t.test', now(), now());
  insert into auth.identities(id, user_id, provider, provider_id, identity_data, created_at, updated_at) values (gen_random_uuid(), p_id, 'apple', p_sub, jsonb_build_object('sub',p_sub), now(), now());
  update public.profiles set full_name='t', phone=p_phone, gender='남성', nationality='베트남' where id=p_id;
end $$;
select pg_temp.mk('11111111-1111-4111-8111-111111111111','subA','0901234567');
create temp table ref as select * from bookings where booking_no='MS-261228-9781';
create temp table prs as select id, row_number() over (order by id) n from providers where id in (select provider_id from bookings where booking_no in ('MS-261228-9781','MS-261228-4104','MS-261228-9602','MS-261228-9622'));
grant all on ref, prs to authenticated;
create function pg_temp.bk(p_k text, p_c uuid, p_g uuid, p_at timestamptz, p_n int) returns void language plpgsql as $$
declare h text; m text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub',p_c,'role','authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', p_c::text, true);
  set local role authenticated;
  begin
    insert into public.bookings(customer_id,provider_id,service_id,scheduled_at,location_type,hotel_name,address,lat,lng,place_id,status,payment_method,amount_vnd,group_id)
    select p_c,(select id from prs where n=p_n),service_id,p_at,location_type,hotel_name,address,lat,lng,place_id,'requested',payment_method,amount_vnd,p_g from ref;
    reset role; insert into t values (p_k,'OK');
  exception when others then
    get stacked diagnostics h = pg_exception_hint, m = message_text;
    reset role; insert into t values (p_k,'막힘 '||coalesce(h,'')||' '||left(m,40));
  end;
end $$;
select pg_temp.bk('1 첫 예약 → OK','11111111-1111-4111-8111-111111111111','aaaaaaaa-0000-4000-8000-000000000001', now()+interval '2 hours',1);
select pg_temp.bk('2 같은 묶음 다른 마사지사 → OK','11111111-1111-4111-8111-111111111111','aaaaaaaa-0000-4000-8000-000000000001', now()+interval '2 hours',2);
select pg_temp.bk('3 새 예약 → 막힘','11111111-1111-4111-8111-111111111111','aaaaaaaa-0000-4000-8000-000000000002', now()+interval '5 hours',3);
select pg_temp.bk('4 묶음 번호만 같고 시각 다름 → 막힘','11111111-1111-4111-8111-111111111111','aaaaaaaa-0000-4000-8000-000000000001', now()+interval '9 hours',3);
update bookings set status='cancelled', cancelled_at=now(), cancelled_by='customer', scheduled_at=now()+interval '40 minutes' where customer_id='11111111-1111-4111-8111-111111111111';
select pg_temp.bk('5 취소 뒤 → OK','11111111-1111-4111-8111-111111111111','aaaaaaaa-0000-4000-8000-000000000003', now()+interval '2 hours',1);
update bookings set scheduled_at=now()-interval '5 minutes' where group_id='aaaaaaaa-0000-4000-8000-000000000003';
select pg_temp.bk('6 안 받고 지난 신청 뒤 → OK','11111111-1111-4111-8111-111111111111','aaaaaaaa-0000-4000-8000-000000000004', now()+interval '2 hours',1);
update bookings set status='confirmed', scheduled_at=now()-interval '1 hour' where group_id='aaaaaaaa-0000-4000-8000-000000000004';
select pg_temp.bk('7 수락된 예약 1시간 지남 → 막힘','11111111-1111-4111-8111-111111111111','aaaaaaaa-0000-4000-8000-000000000005', now()+interval '2 hours',2);
update bookings set scheduled_at=now()-interval '4 hours' where group_id='aaaaaaaa-0000-4000-8000-000000000004';
select pg_temp.bk('8 수락된 예약 4시간 지남 → OK','11111111-1111-4111-8111-111111111111','aaaaaaaa-0000-4000-8000-000000000005', now()+interval '2 hours',2);
-- 탈퇴(앱과 같은 함수) → 재가입
select set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}',true), set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
set local role authenticated; select public.delete_my_account(); reset role;
insert into t select '9 탈퇴 뒤 이력: 임박취소 2, 해시 3', cardinality(late_at)||' / '||cardinality(id_hashes)||' / '||(id_hashes::text like '%0901%')::text from penalty_carry;
select pg_temp.mk('22222222-2222-4222-8222-222222222222','subA','0999999999');
select pg_temp.bk('10 같은 애플 계정 재가입 예약 → OK','22222222-2222-4222-8222-222222222222','aaaaaaaa-0000-4000-8000-000000000006', now()+interval '2 hours',1);
insert into t select '11 재가입 프로필 취소 이력 2', cancel_count::text||' 제한 '||coalesce(booking_blocked_until::text,'없음') from profiles where id='22222222-2222-4222-8222-222222222222';
-- 제한 중 탈퇴 → 다른 로그인, 같은 전화(84 표기) 재가입
update bookings set status='cancelled', cancelled_at=now(), cancelled_by='provider' where customer_id='22222222-2222-4222-8222-222222222222';
update profiles set booking_blocked_until=now()+interval '5 days' where id='22222222-2222-4222-8222-222222222222';
delete from profiles where id='22222222-2222-4222-8222-222222222222'; delete from auth.users where id='22222222-2222-4222-8222-222222222222';
select pg_temp.mk('33333333-3333-4333-8333-333333333333','subB','+84 999 999 999');
select pg_temp.bk('12 제한 중 탈퇴 뒤 같은 전화 → 막힘','33333333-3333-4333-8333-333333333333','aaaaaaaa-0000-4000-8000-000000000007', now()+interval '2 hours',1);
select pg_temp.mk('44444444-4444-4444-8444-444444444444','subC','0977777777');
select pg_temp.bk('13 관계없는 손님 → OK','44444444-4444-4444-8444-444444444444','aaaaaaaa-0000-4000-8000-000000000008', now()+interval '2 hours',1);
insert into t select '14 관계없는 손님 이력 0', cancel_count::text from profiles where id='44444444-4444-4444-8444-444444444444';
insert into t select '15 손님 권한으로 이력표 읽기', has_table_privilege('authenticated','public.penalty_carry','select')::text||' '||has_function_privilege('anon','public.customer_id_hashes(uuid)','execute')::text;
select k||'  =>  '||v from t;