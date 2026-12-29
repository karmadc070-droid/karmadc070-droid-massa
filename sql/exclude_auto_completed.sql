-- 자동 완료(마사지사가 '완료'를 누르지 않은 예약)는 실적·무료 20건·매출·보상에서 뺀다. 기록은 '자동 완료'로 남긴다 (2026-12-29)
do $do$
declare r record; d text; n int;
begin
  for r in select * from (values
    ('founding_used(uuid)', $a$and status in ('confirmed', 'on_the_way', 'in_progress', 'completed')$a$,
       $b$and status in ('confirmed', 'on_the_way', 'in_progress', 'completed')
     and not auto_completed$b$, 1),
    ('admin_provider_fees()', $a$b.status = 'completed'$a$, $b$b.status = 'completed' and not b.auto_completed$b$, 2),
    ('admin_provider_list()', $a$x.status = 'completed'$a$, $b$x.status = 'completed' and not x.auto_completed$b$, null),
    ('provider_booking_customers(uuid[])', $a$x.status = 'completed'$a$, $b$x.status = 'completed' and not x.auto_completed$b$, 1),
    ('admin_dashboard(text,integer)', $a$filter (where b.status = 'completed')$a$, $b$filter (where b.status = 'completed' and not b.auto_completed)$b$, 4),
    ('referral_reward_on_complete()', $a$b.status = 'completed' and b.id$a$, $b$b.status = 'completed' and not b.auto_completed and b.id$b$, 2),
    ('referral_reward_on_complete()', $a$  -- 손님: 이 손님의$a$, $b$  if new.auto_completed then return null; end if;  -- 자동 완료는 실제 서비스로 확인되지 않아 보상하지 않는다
  -- 손님: 이 손님의$b$, 1),
    ('partner_commission_on_complete()', $a$  update partner_bookings pb$a$, $b$  if new.auto_completed then return null; end if;  -- 자동 완료는 정산하지 않는다
  update partner_bookings pb$b$, 1)
  ) v(f, a, b, cnt)
  loop
    d := pg_get_functiondef(('public.' || r.f)::regprocedure);
    n := (length(d) - length(replace(d, r.a, ''))) / length(r.a);
    if position(r.b in d) > 0 and (n = 0 or position(r.a in r.b) > 0) then continue; end if;   -- 이미 적용됨
    if n = 0 or n <> coalesce(r.cnt, n) then raise exception '% 바꿀 곳이 % 군데', r.f, n; end if;
    execute replace(d, r.a, r.b);
  end loop;
end $do$;
