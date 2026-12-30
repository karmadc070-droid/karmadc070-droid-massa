-- 방문 확인 시험 (되돌림) (2026-12-30)
create temp table t(i serial, k text, v text); grant all on t to authenticated; grant usage on sequence t_i_seq to authenticated;
create temp table x as select b.id, b.customer_id c, b.provider_id p, pr.profile_id u, pr.reject_count rc from bookings b join providers pr on pr.id=b.provider_id where b.booking_no='MS-261228-4104';
grant select on x to authenticated;
create function pg_temp.setb(a interval) returns void language plpgsql as $$ begin
  set local session_replication_role = replica;
  update bookings set status='confirmed', accepted_at=now()-a, needs_confirm=true, customer_confirmed_at=null, cancelled_at=null, cancelled_by=null, cancel_reason=null, rejected_at=null, scheduled_at=now()+interval '2 hours' where id=(select id from x);
  delete from messages where customer_id=(select c from x) and provider_id=(select p from x);
  set local session_replication_role = origin; end $$;
create function pg_temp.run(k text, who uuid, q text) returns void language plpgsql as $$
declare h text; m text; n int; begin
  perform set_config('request.jwt.claims', json_build_object('sub',who,'role','authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', who::text, true);
  set local role authenticated;
  begin execute q; get diagnostics n = row_count; reset role; insert into t(k,v) values(k,'OK '||n);
  exception when others then get stacked diagnostics h=pg_exception_hint, m=message_text; reset role; insert into t(k,v) values(k,'막힘 '||h||' '||m); end; end $$;
update profiles set booking_blocked_until=null where id=(select c from x);
select pg_temp.setb('5 minutes');
select pg_temp.run('1 확인 전 출발 → not_confirmed',(select u from x),'update bookings set status=''on_the_way'' where id=(select id from x)');
select pg_temp.run('2 남이 확인 → 막힘',(select u from x),'select confirm_visit((select id from x))');
select pg_temp.run('3 손님이 열을 직접 고침 → 막힘',(select c from x),'update bookings set customer_confirmed_at=now() where id=(select id from x)');
insert into t(k,v) select '4 5분째 자동 취소 0', cancel_unconfirmed_bookings()::text;
select pg_temp.run('5 손님 확인 → OK',(select c from x),'select confirm_visit((select id from x))');
select pg_temp.run('6 확인 뒤 출발 → OK',(select u from x),'update bookings set status=''on_the_way'' where id=(select id from x)');
select pg_temp.setb('11 minutes');
set local session_replication_role = replica; insert into messages(customer_id,provider_id,sender_role,body,created_at) select c,p,'customer','t',now()-interval '5 minutes' from x; set local session_replication_role = origin;
insert into t(k,v) select '7 채팅한 손님은 취소 0', cancel_unconfirmed_bookings()::text;
select pg_temp.setb('11 minutes');
insert into t(k,v) select '8 11분 미확인 취소 1', cancel_unconfirmed_bookings()::text;
insert into t(k,v) select '9 상태', status||' '||cancelled_by from bookings where id=(select id from x);
insert into t(k,v) select '10 한 번은 제한 없음', coalesce(booking_blocked_until::text,'없음') from profiles where id=(select c from x);
insert into t(k,v) select '11 알림', string_agg(kind,', ' order by kind) from notifications where created_at=now();
select pg_temp.run('12 취소 뒤 확인 → bad_status',(select c from x),'select confirm_visit((select id from x))');
set local session_replication_role = replica;
create temp table y as select * from bookings where id=(select id from x); update y set id=gen_random_uuid(), booking_no='TEST-Y', group_id=null; insert into bookings select * from y;
set local session_replication_role = origin;
select pg_temp.setb('11 minutes');
insert into t(k,v) select '13 두 번째 취소 1', cancel_unconfirmed_bookings()::text;
insert into t(k,v) select '14 두 번이어도 제한 없음', coalesce(booking_blocked_until::text,'없음') from profiles where id=(select c from x);
insert into t(k,v) select '15 마사지사 벌점 그대로', (pr.reject_count is not distinct from x.rc)::text from x join providers pr on pr.id=x.p;
insert into t(k,v) select '16 임박 취소로 안 셈(다른 예약 몫과 같음)', apply_customer_penalty((select c from x), false)||' = '||(select count(*) from bookings b, x where b.customer_id=x.c and b.created_at>=now()-interval '30 days' and b.cancelled_by is distinct from 'no_confirm' and (b.no_show_at is not null or b.cancelled_by='no_reply' or (b.cancelled_at is not null and coalesce(b.cancelled_by,'') not in ('expired','provider','provider_waived') and b.scheduled_at-b.cancelled_at<interval '1 hour')));
select pg_temp.setb('11 minutes'); update bookings set needs_confirm=false where id=(select id from x);
insert into t(k,v) select '17 옛 앱 예약은 취소 0', cancel_unconfirmed_bookings()::text;
select pg_temp.run('18 옛 앱 예약 출발 → OK',(select u from x),'update bookings set status=''on_the_way'' where id=(select id from x)');
select pg_temp.setb('1 minute'); set local session_replication_role = replica; update bookings set status='requested', accepted_at=null, group_id=null where id=(select id from x); set local session_replication_role = origin;
select pg_temp.run('19 수락 → OK',(select u from x),'select accept_booking((select id from x))');
insert into t(k,v) select '20 수락 알림 종류', string_agg(kind,', ') from notifications where created_at=now() and kind in ('booking_confirm_ask','booking_confirmed');
select k||'  =>  '||coalesce(v,'(없음)') from t order by i;