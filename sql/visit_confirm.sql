-- 방문 확인: 마사지사가 수락하면 손님이 10분 안에 '네, 와 주세요'를 눌러야 출발할 수 있다 (2026-12-30 사용자 승인)
-- 새 앱 화면이 만든 예약(needs_confirm)에만 적용한다. 옛 버전 앱에는 누를 버튼이 없어서 자동 취소하면 안 된다.
alter table public.bookings add column if not exists needs_confirm boolean not null default false;
alter table public.bookings add column if not exists customer_confirmed_at timestamptz;
alter table public.booking_superseded add column if not exists needs_confirm boolean;
alter table public.booking_superseded add column if not exists customer_confirmed_at timestamptz;

-- 손님이 누르는 확인 버튼
create or replace function public.confirm_visit(p_id uuid)
 returns void language plpgsql security definer set search_path to ''
as $function$
declare b public.bookings;
begin
  select * into b from public.bookings where id = p_id for update;
  if not found or b.customer_id is distinct from auth.uid() then
    raise exception '권한이 없습니다.' using errcode = '42501';
  end if;
  if b.customer_confirmed_at is not null then return; end if;
  if b.status <> 'confirmed' then
    raise exception '이미 취소되었거나 확인할 수 없는 예약입니다.' using errcode = 'P0001', hint = 'bad_status';
  end if;
  update public.bookings set customer_confirmed_at = now() where id = p_id;
  insert into public.notifications (user_id, title, body, kind, booking_id)
  select r.u, '손님이 방문을 확인했습니다. 출발하셔도 됩니다',
         b.booking_no || ' · ' || to_char(b.scheduled_at at time zone 'Asia/Ho_Chi_Minh', 'MM/DD HH24:MI'), 'booking_visit_ok', b.id
    from (select owner_id as u from public.providers where id = b.provider_id
          union select profile_id from public.providers where id = b.provider_id) r
   where r.u is not null;
end $function$;
revoke all on function public.confirm_visit(uuid) from public, anon;
grant execute on function public.confirm_visit(uuid) to authenticated;

-- 수락 뒤 10분 안에 확인이 없으면 취소한다. 크론이 매분 부른다.
-- 수락 뒤에 채팅으로 말을 건 손님은 연락이 되는 사람이므로 취소하지 않는다.
create or replace function public.cancel_unconfirmed_bookings()
 returns integer language plpgsql security definer set search_path to ''
as $function$
declare b record; n integer := 0;
begin
  for b in
    select bk.id, bk.customer_id from public.bookings bk
     where bk.status = 'confirmed' and bk.needs_confirm and bk.customer_confirmed_at is null
       and bk.accepted_at < now() - interval '10 minutes'
       and not exists (select 1 from public.messages m
                        where m.customer_id = bk.customer_id and m.provider_id = bk.provider_id
                          and m.sender_role = 'customer' and m.created_at >= bk.accepted_at)
     for update skip locked
  loop
    update public.bookings
       set status = 'cancelled', cancelled_at = now(), cancelled_by = 'no_confirm', cancel_reason = '손님 방문 확인 없음'
     where id = b.id;
    -- 30일 안에 두 번이면 7일 동안 새 예약을 막는다
    if (select count(*) from public.bookings x
         where x.customer_id = b.customer_id and x.cancelled_by = 'no_confirm'
           and x.cancelled_at >= now() - interval '30 days') >= 2 then
      update public.profiles
         set booking_blocked_until = greatest(booking_blocked_until, now() + interval '7 days')
       where id = b.customer_id;
    end if;
    n := n + 1;
  end loop;
  return n;
end $function$;
revoke all on function public.cancel_unconfirmed_bookings() from public, anon, authenticated;

-- 기존 함수는 필요한 줄만 바꾼다. 찾는 문장이 정확히 한 번 나오지 않으면 전체를 되돌린다.
create function pg_temp.patch(fn regprocedure, a text, b text) returns void language plpgsql as $p$
declare d text := pg_get_functiondef(fn); k int;
begin
  k := (length(d) - length(replace(d, a, ''))) / length(a);
  if k <> 1 then raise exception '% 에서 바꿀 문장이 %번 나옴: %', fn, k, left(a, 60); end if;
  execute replace(d, a, b);
end $p$;

select pg_temp.patch('public.guard_booking_write()',
  $a$or new.accepted_at is not null or new.rejected_at is not null$a$,
  $b$or new.accepted_at is not null or new.rejected_at is not null or new.customer_confirmed_at is not null$b$);
select pg_temp.patch('public.guard_booking_write()',
  $a$'최근 임박 취소·노쇼가 누적되어 %$a$,
  $b$'최근 취소·노쇼·방문 미확인이 누적되어 %$b$);
select pg_temp.patch('public.guard_booking_write()',
  $a$    if new.status is distinct from old.status then
$a$,
  $b$    if new.status is distinct from old.status then
      if old.needs_confirm and old.customer_confirmed_at is null and new.status in ('on_the_way', 'in_progress', 'completed') then
        raise exception 'Khách chưa xác nhận. Vui lòng chưa xuất phát. (손님이 아직 방문을 확인하지 않았습니다.)' using errcode = '42501', hint = 'not_confirmed';
      end if;
$b$);

select pg_temp.patch('public.notify_booking_event()',
  $a$  if new.status = 'confirmed' then
$a$,
  $b$  if new.status = 'confirmed' and new.needs_confirm then
    v_kind := 'booking_confirm_ask'; v_title := '테라피스트가 수락했습니다. 10분 안에 방문을 확인해 주세요';
  elsif new.status = 'confirmed' then
$b$);
select pg_temp.patch('public.notify_booking_event()',
  $a$  elsif new.status = 'cancelled' and new.cancelled_by = 'no_reply' then
$a$,
  $b$  elsif new.status = 'cancelled' and new.cancelled_by = 'no_confirm' then
    -- 손님이 10분 안에 방문 확인을 안 누름 (2026-12-30)
    insert into notifications (user_id, title, body, kind, booking_id)
    values (new.customer_id, '방문 확인이 없어 예약이 취소되었습니다', v_body, 'booking_unconfirmed', new.id);
    insert into notifications (user_id, title, body, kind, booking_id)
    select u, '손님이 확인하지 않아 취소되었습니다. 출발하지 마세요', v_body, 'booking_no_confirm', new.id
    from (select owner_id as u from providers where id = new.provider_id
          union select profile_id from providers where id = new.provider_id) r
    where u is not null;
    return new;
  elsif new.status = 'cancelled' and new.cancelled_by = 'no_reply' then
$b$);

-- 방문 미확인은 위 함수가 따로 세므로 임박 취소에는 넣지 않는다
select pg_temp.patch('public.apply_customer_penalty(uuid,boolean)',
  $a$'provider_waived')$a$, $b$'provider_waived', 'no_confirm')$b$);
select pg_temp.patch('public.keep_penalty_on_delete()',
  $a$'provider_waived')$a$, $b$'provider_waived', 'no_confirm')$b$);

-- 다른 마사지사에게 넘기는 사본에도 표시를 이어 준다
select pg_temp.patch('public.fanout_stale_bookings(integer,integer)',
  $a$payment_method, group_id, status)$a$, $b$payment_method, group_id, status, needs_confirm)$b$);
select pg_temp.patch('public.fanout_stale_bookings(integer,integer)',
  $a$b.payment_method, b.group_id, 'requested')$a$, $b$b.payment_method, b.group_id, 'requested', b.needs_confirm)$b$);

notify pgrst, 'reload schema';