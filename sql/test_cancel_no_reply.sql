-- '손님 답 없음' 취소 시험 (되돌림) (2026-12-29)
create temp table t(k text, v text); grant all on t to authenticated;
create temp table x as select b.id, b.customer_id c, b.provider_id p, pr.profile_id u, pr.reject_count rc from bookings b join providers pr on pr.id=b.provider_id where b.booking_no='MS-261228-4104';
grant select on x to authenticated;
set local session_replication_role = replica;
update bookings set status='confirmed', accepted_at=now()-interval '30 minutes' where id=(select id from x);
delete from messages where customer_id=(select c from x) and provider_id=(select p from x);
set local session_replication_role = origin;
create function pg_temp.go(k text, who uuid) returns void language plpgsql as $$
declare h text; m text; begin
  perform set_config('request.jwt.claims', json_build_object('sub',who,'role','authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', who::text, true);
  set local role authenticated;
  begin perform public.cancel_no_reply((select id from x)); reset role; insert into t values(k,'OK');
  exception when others then get stacked diagnostics h=pg_exception_hint, m=message_text; reset role; insert into t values(k,'막힘 '||h||' '||m); end; end $$;
create function pg_temp.msg(r text, a interval) returns void language sql as $$
  insert into messages(customer_id,provider_id,sender_role,body,created_at) select c,p,r,'t',now()-a from x $$;
select pg_temp.go('1 남이 누름 → 막힘','11111111-1111-4111-8111-111111111111');
select pg_temp.go('2 메시지 없음 → need_message',(select u from x));
set local session_replication_role = replica; select pg_temp.msg('provider','3 minutes'); set local session_replication_role = origin;
select pg_temp.go('3 3분 전 메시지 → wait_more',(select u from x));
set local session_replication_role = replica; update messages set created_at=now()-interval '12 minutes' where body='t'; select pg_temp.msg('customer','5 minutes'); set local session_replication_role = origin;
select pg_temp.go('4 손님 답장 → replied',(select u from x));
delete from messages where body='t' and sender_role='customer' and customer_id=(select c from x);
select pg_temp.go('5 12분 답 없음 → OK',(select u from x));
insert into t select '6 상태', status||' '||cancelled_by||' '||cancel_reason from bookings where id=(select id from x);
insert into t select '7 손님 이력 1', cancel_count::text from profiles where id=(select c from x);
insert into t select '8 마사지사 벌점 그대로', (pr.reject_count is not distinct from x.rc)::text from x join providers pr on pr.id=x.p;
insert into t select '9 알림', string_agg(title,' / ') from notifications where created_at=now();
select k||'  =>  '||v from t;
