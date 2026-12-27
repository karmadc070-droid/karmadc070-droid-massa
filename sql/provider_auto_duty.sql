-- 마사지사 자동 출퇴근(알람처럼 매일 정한 시각에 켜고 끄기): 칼럼·적용 함수·본인 수정 허용 (2026-12-27)
-- 하노이 시각 기준. 정한 시각이 '지나간 순간' 에 한 번만 바꾼다 — 그 사이 마사지사가 손으로 바꾼 건 그대로 둔다.
-- 서버 crontab 이 5분마다 apply_auto_duty() 를 부른다.

alter table public.providers
  add column if not exists auto_duty boolean not null default false,
  add column if not exists auto_on time,
  add column if not exists auto_off time,
  add column if not exists auto_on_last timestamptz,
  add column if not exists auto_off_last timestamptz;

-- 본인이 고칠 수 있는 칼럼에 auto_duty·auto_on·auto_off 를 더한다 (auto_*_last 는 서버만 쓴다). 나머지는 기존 그대로.
create or replace function public.guard_provider_write()
 returns trigger
 language plpgsql
 set search_path to 'public'
as $function$
declare
  uid uuid := auth.uid();
  ch  text[];
begin
  if current_user not in ('authenticated', 'anon') or public.is_reviewer() then  -- is_reviewer: 관리자·심사자
    return new;
  end if;

  if tg_op = 'INSERT' then
    -- 신청은 '심사 대기, 아무 표시 없음' 으로만. fee_tier 는 컬럼 기본값(vip) 그대로여야 한다
    if new.application_status is distinct from 'pending'
       or coalesce(new.is_verified, false) or coalesce(new.credential_verified, false) or coalesce(new.hygiene_certified, false)
       or new.credential_checked_at is not null or new.hygiene_checked_at is not null
       or coalesce(new.rating, 0) <> 0 or coalesce(new.review_count, 0) <> 0
       or coalesce(new.penalty_level, 0) <> 0 or coalesce(new.reject_count, 0) <> 0 or new.suspended_until is not null
       or coalesce(new.sort_priority, 0) <> 0 or new.deposit_code is not null
       or new.reviewed_at is not null or new.reviewed_by is not null
       or new.fee_tier is distinct from 'vip' or new.fee_tier_at is not null or new.fee_tier_by is not null
       or (new.profile_id is not null and new.profile_id <> uid)
       or (new.owner_id is not null and new.owner_id <> uid) then
      raise exception '제공자 신청은 심사 대기 상태로만 만들 수 있습니다.' using errcode = '42501';
    end if;
    return new;
  end if;

  ch := public.changed_columns(to_jsonb(old), to_jsonb(new));
  if cardinality(ch) = 0 then
    return new;
  end if;
  if not ch <@ array['display_name', 'photo_url', 'photo_urls', 'bio', 'service_area', 'phone', 'business_hours',
                     'is_active', 'on_duty_since', 'lat', 'lng', 'last_lat', 'last_lng', 'last_seen_at',
                     'application_status', 'reject_reason', 'auto_duty', 'auto_on', 'auto_off'] then
    raise exception '이 항목은 운영팀만 바꿀 수 있습니다: %', array_to_string(ch, ', ') using errcode = '42501';
  end if;
  if ch && array['application_status', 'reject_reason']
     and not (old.application_status = 'rejected' and new.application_status = 'pending' and new.reject_reason is null) then
    raise exception '반려된 신청을 다시 제출하는 것만 할 수 있습니다.' using errcode = '42501';
  end if;
  if 'is_active' = any(ch) and new.is_active and old.suspended_until > now() then
    raise exception '예약 접수 정지 기간(%까지)에는 다시 켤 수 없습니다.',
      to_char(old.suspended_until at time zone 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD HH24:MI') using errcode = '42501';
  end if;
  -- 정지 중에는 근무 중으로도 켤 수 없다. is_active 만 막으면 「지금 받기」로 새어 나간다.
  if 'on_duty_since' = any(ch) and new.on_duty_since is not null and old.suspended_until > now() then
    raise exception '예약 접수 정지 기간(%까지)에는 근무 중으로 켤 수 없습니다.',
      to_char(old.suspended_until at time zone 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD HH24:MI') using errcode = '42501';
  end if;
  return new;
end $function$;

-- 가장 최근에 지나간 출근·퇴근 시각 중 늦은 쪽을, 아직 적용 안 했으면 적용한다.
-- 예: 10:00 출근·22:00 퇴근, 지금 15:00 → 가장 최근 일은 오늘 10:00 출근 → 켠다(한 번만).
-- 정지 기간(suspended_until)에는 켜지 않는다. 바꾼 사람 수를 돌려준다.
create or replace function public.apply_auto_duty()
 returns integer
 language plpgsql
 security definer
 set search_path = public
as $function$
declare
  r record;
  nowv timestamp := now() at time zone 'Asia/Ho_Chi_Minh';
  on_v timestamp; off_v timestamp; on_t timestamptz; off_t timestamptz;
  n integer := 0;
begin
  for r in select id, is_active, auto_on, auto_off, auto_on_last, auto_off_last, suspended_until
             from providers
            where auto_duty and auto_on is not null and auto_off is not null and auto_on <> auto_off
              and application_status = 'approved'
  loop
    on_v := nowv::date + r.auto_on;   if on_v > nowv then on_v := on_v - interval '1 day'; end if;
    off_v := nowv::date + r.auto_off; if off_v > nowv then off_v := off_v - interval '1 day'; end if;
    on_t := on_v at time zone 'Asia/Ho_Chi_Minh';
    off_t := off_v at time zone 'Asia/Ho_Chi_Minh';
    if on_t > off_t then
      if on_t > coalesce(r.auto_on_last, '-infinity') then
        if coalesce(r.suspended_until, '-infinity') <= now() then
          update providers set is_active = true, auto_on_last = on_t where id = r.id;
          if not r.is_active then n := n + 1; end if;
        else
          update providers set auto_on_last = on_t where id = r.id;
        end if;
      end if;
    else
      if off_t > coalesce(r.auto_off_last, '-infinity') then
        update providers set is_active = false, auto_off_last = off_t where id = r.id;
        if r.is_active then n := n + 1; end if;
      end if;
    end if;
  end loop;
  return n;
end $function$;

revoke all on function public.apply_auto_duty() from public, anon, authenticated;
