-- 마사지 끝나는 시각에 완료를 안 누른 마사지사에게 '완료를 눌러 주세요' 푸시를 1번 보내고, 끝나는 시각 + 2시간이 지나면 자동 완료한다 (2026-12-06)
-- 사용자 결정: 요청 → 수락 → 완료(마사지사) / 자동 완료. 크론은 10분마다 remind → complete 순서로 부른다.

alter table bookings add column if not exists complete_reminded_at timestamptz;
comment on column bookings.complete_reminded_at is '완료 요청 푸시를 보낸 시각 (remind_complete_bookings)';

create or replace function public.remind_complete_bookings()
 returns integer
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  n integer;
begin
  with due as (
    update bookings b
       set complete_reminded_at = now()
      from services s
     where s.id = b.service_id
       and b.status in ('confirmed', 'on_the_way', 'in_progress')
       and b.complete_reminded_at is null
       and b.scheduled_at + make_interval(mins => coalesce(s.duration_min, 0)) <= now()
    returning b.id, b.provider_id, b.booking_no, b.scheduled_at
  )
  insert into notifications (user_id, title, body, kind, booking_id)
  select r.u, '마사지가 끝났으면 완료를 눌러 주세요',
         d.booking_no || ' · ' || to_char(d.scheduled_at at time zone 'Asia/Ho_Chi_Minh', 'MM/DD HH24:MI'),
         'complete_reminder', d.id
    from due d
    cross join lateral (select owner_id as u from providers where id = d.provider_id
                        union select profile_id from providers where id = d.provider_id) r
   where r.u is not null;
  get diagnostics n = row_count;
  return n;
end $function$;

create or replace function public.complete_stale_bookings()
 returns integer
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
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
     and b.status in ('confirmed', 'on_the_way', 'in_progress')
     and b.scheduled_at + make_interval(mins => coalesce(s.duration_min, 0)) < cut;
  get diagnostics n = row_count;
  return n;
end $function$;
