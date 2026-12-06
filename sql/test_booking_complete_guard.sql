-- booking_complete_guard.sql·chat_contact_guard.sql 의 시각 규칙·자동 종료 표시·채팅 연락처 차단을 확인하는 테스트 (로컬 재현 DB 전용, 끝에 rollback)
\set ON_ERROR_STOP 1
begin;
\ir booking_complete_guard.sql
\ir chat_contact_guard.sql
-- 두 번 적용해도 안전한지
\ir booking_complete_guard.sql

-- 재현 DB 는 --no-privileges 로 받아 권한이 없다. 운영처럼 앱 역할에 표 권한을 준다(RLS 는 그대로)
grant usage on schema public, auth to authenticated, anon;
grant all on all tables in schema public to authenticated, anon;
grant execute on all functions in schema auth to authenticated, anon;
alter table bookings disable trigger trg_guard_booking_distance;
alter table bookings disable trigger trg_require_customer_basics;
alter table bookings disable trigger trg_guard_rejected_rebook;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000c1', 'c1@test.local'),
  ('00000000-0000-0000-0000-0000000000d1', 'p1@test.local');
insert into profiles (id) values ('00000000-0000-0000-0000-0000000000c1'), ('00000000-0000-0000-0000-0000000000d1') on conflict do nothing;
insert into providers (id, display_name, application_status, is_active, profile_id)
values ('00000000-0000-0000-0000-0000000000a1', '[TEST] p1', 'pending', false, '00000000-0000-0000-0000-0000000000d1');
insert into services (id, name, duration_min, price_vnd) values ('00000000-0000-0000-0000-0000000000f1', 't', 90, 600000);

-- b1 1시간 뒤·확정 / b2 10분 전 시작·진행 중 / b3 40분 전 시작·진행 중 / b4 7시간 전 예약을 방금 수락 / b5 20분 뒤·이동 중 / b6 5시간 전·확정(자동 완료 대상)
insert into bookings (id, customer_id, provider_id, service_id, scheduled_at, status, amount_vnd)
select ('00000000-0000-0000-0000-0000000000b' || k)::uuid, '00000000-0000-0000-0000-0000000000c1'::uuid,
       '00000000-0000-0000-0000-0000000000a1'::uuid, '00000000-0000-0000-0000-0000000000f1'::uuid, now() + d, 'requested'::booking_status, 600000
  from (values (1, interval '1 hour'), (2, interval '-10 min'), (3, interval '-40 min'),
               (4, interval '-7 hour'), (5, interval '20 min'), (6, interval '-5 hour')) v(k, d);
update bookings set status = 'confirmed',   accepted_at = now() - interval '5 min' where id = '00000000-0000-0000-0000-0000000000b1';
update bookings set status = 'in_progress', accepted_at = now() - interval '2 hour' where id in ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000b3');
update bookings set status = 'confirmed',   accepted_at = now() - interval '1 min' where id = '00000000-0000-0000-0000-0000000000b4';
update bookings set status = 'on_the_way',  accepted_at = now() - interval '1 hour' where id = '00000000-0000-0000-0000-0000000000b5';
update bookings set status = 'confirmed',   accepted_at = now() - interval '6 hour' where id = '00000000-0000-0000-0000-0000000000b6';

-- 마사지사로 행동한다
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000d1';

do $$ begin
  begin
    update bookings set status = 'in_progress' where id = '00000000-0000-0000-0000-0000000000b1';
    raise exception 'FAIL b1 arrive 1h early should be blocked';
  exception when insufficient_privilege then if sqlerrm not like '%도착%' then raise exception 'FAIL b1 wrong error %', sqlerrm; end if; raise notice 'PASS b1 arrive early blocked'; end;
end $$;
do $$ begin
  update bookings set status = 'on_the_way' where id = '00000000-0000-0000-0000-0000000000b1';
  if (select status from bookings where id = '00000000-0000-0000-0000-0000000000b1') <> 'on_the_way' then raise exception 'FAIL b1 depart'; end if;
  raise notice 'PASS b1 depart before time allowed';
end $$;
do $$ begin
  begin
    update bookings set status = 'completed', completed_at = now() where id = '00000000-0000-0000-0000-0000000000b2';
    raise exception 'FAIL b2 complete 10min after start should be blocked';
  exception when insufficient_privilege then if sqlerrm not like '%완료%' then raise exception 'FAIL b2 wrong error %', sqlerrm; end if; raise notice 'PASS b2 complete too early blocked'; end;
end $$;
do $$ begin
  update bookings set status = 'completed', completed_at = now() where id = '00000000-0000-0000-0000-0000000000b3';
  if (select status::text || '|' || auto_completed from bookings where id = '00000000-0000-0000-0000-0000000000b3') <> 'completed|false' then raise exception 'FAIL b3'; end if;
  raise notice 'PASS b3 complete 40min after start allowed, auto_completed=false';
end $$;
do $$ begin
  begin
    update bookings set status = 'completed', completed_at = now() where id = '00000000-0000-0000-0000-0000000000b4';
    raise exception 'FAIL b4 complete right after late accept should be blocked';
  exception when insufficient_privilege then if sqlerrm not like '%완료%' then raise exception 'FAIL b4 wrong error %', sqlerrm; end if; raise notice 'PASS b4 late accept then instant complete blocked'; end;
end $$;
do $$ begin
  update bookings set status = 'in_progress' where id = '00000000-0000-0000-0000-0000000000b5';
  raise notice 'PASS b5 arrive 20min early allowed';
end $$;
do $$ begin
  begin
    update bookings set auto_completed = true where id = '00000000-0000-0000-0000-0000000000b5';
    raise exception 'FAIL provider set auto_completed';
  exception when insufficient_privilege then if sqlerrm not like '%상태만%' then raise exception 'FAIL auto flag wrong error %', sqlerrm; end if; raise notice 'PASS provider cannot set auto_completed'; end;
end $$;

-- 채팅: 마사지사가 먼저 보낸다
do $$ declare ok text[] := array['Em xin địa chỉ ạ', 'MS-261205-8553 phòng 604', 'Giá 850.000đ, 90 phút', 'Em đến lúc 21:50 nhé'];
              bad text[] := array['0335866391', '0335 866 391', '+82 10 3862 1490', '821038621490', 'Cho e xin số liên lạc ạ', 'cho em sđt nhé', 'Zalo em nhé', '전화번호 알려주세요'];
              s text; begin
  foreach s in array ok loop
    insert into messages (customer_id, provider_id, sender_role, body)
    values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 'provider', s);
  end loop;
  raise notice 'PASS chat ok messages % sent', cardinality(ok);
  foreach s in array bad loop
    begin
      insert into messages (customer_id, provider_id, sender_role, body)
      values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 'provider', s);
      raise exception 'FAIL chat should block: %', s;
    exception when insufficient_privilege then if sqlerrm not like '%연락처%' and sqlerrm not like '%메신저%' then raise exception 'FAIL chat wrong error % / %', s, sqlerrm; end if; end;
  end loop;
  raise notice 'PASS chat blocked % contact messages', cardinality(bad);
end $$;

reset role;

-- 자동 완료는 auto_completed=true, 이미 끝난 b3 는 그대로
do $$ declare n int; begin
  n := public.complete_stale_bookings();
  if (select auto_completed from bookings where id = '00000000-0000-0000-0000-0000000000b6') is not true then raise exception 'FAIL b6 auto flag'; end if;
  if (select auto_completed from bookings where id = '00000000-0000-0000-0000-0000000000b3') then raise exception 'FAIL b3 changed'; end if;
  if (select status from bookings where id = '00000000-0000-0000-0000-0000000000b4') <> 'completed' then raise exception 'FAIL b4 should auto complete'; end if;
  raise notice 'PASS complete_stale_bookings % rows, flagged auto', n;
end $$;

rollback;
