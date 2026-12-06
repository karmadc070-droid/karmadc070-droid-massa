-- 마사지사가 예약 시각 전에 도착·완료를 누르지 못하게 하고, 자동 완료를 따로 표시한다 (2026-12-06)
-- 운영에서 수락 1분 만에 '완료'가 찍힌 예약이 나왔고, '완료' 대부분이 매시 7분 자동 완료라 실제 시술 수를 알 수 없었다.

alter table public.bookings add column if not exists auto_completed boolean not null default false;
comment on column public.bookings.auto_completed is '매시 자동 완료(complete_stale_bookings)로 끝난 예약. 마사지사·관리자가 완료한 것은 false';

-- 자동 완료는 auto_completed 를 함께 표시한다
create or replace function public.complete_stale_bookings()
 returns integer
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  cut timestamptz := now() - interval '1 hour';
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

-- 마사지사 분기에 시각 규칙을 더한 guard_booking_write (나머지는 운영 정의 그대로)
CREATE OR REPLACE FUNCTION public.guard_booking_write()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  uid      uuid := auth.uid();
  ch       text[];
  blocked  timestamptz;
  cp       record;
  ts       text;
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    select booking_blocked_until into blocked from profiles where id = new.customer_id;
    if blocked > now() then
      raise exception '최근 임박 취소·노쇼가 누적되어 % (하노이 시간)까지 새 예약이 제한됩니다.',
        to_char(blocked at time zone 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD HH24:MI')
        using errcode = '42501', hint = 'booking_blocked';
    end if;
    if coalesce(new.is_paid, false) or new.paid_at is not null or new.paid_krw is not null or new.payment_tx is not null
       or new.no_show_at is not null or new.cancelled_at is not null or new.completed_at is not null
       or new.accepted_at is not null or new.rejected_at is not null
       or new.coupon_id is not null or coalesce(new.discount_vnd, 0) <> 0
       or new.status not in ('requested', 'confirmed') or new.service_id is null then
      raise exception '예약을 만들 수 없는 값이 들어 있습니다.' using errcode = '42501';
    end if;
    -- 손님이 만드는 예약은 언제나 '신청(requested)' 이다 (2026-10-15).
    -- 옛 iOS 앱(1.0.13)이 아직 confirmed 로 바로 넣는다. 그대로 두면 마사지사가
    -- 수락한 적도 없는 예약이 '확정'으로 뜬다 — 실제로 오늘 두 건 그렇게 들어왔다.
    -- 막지 않고 조용히 되돌린다. 막으면 아이폰 손님은 아예 예약을 못 한다.
    new.status := 'requested';
    new.fee_rate := null;  -- 수수료율은 trg_freeze_fee_rate 가 서버 값으로 채운다
    return new;
  end if;

  ch := public.changed_columns(to_jsonb(old), to_jsonb(new));
  if cardinality(ch) = 0 then
    return new;
  end if;

  -- 담당 마사지사: 상태와 그 기록만
  if exists (select 1 from providers pr
              where pr.id = old.provider_id and (pr.profile_id = uid or pr.owner_id = uid)) then
    if not ch <@ array['status', 'accepted_at', 'completed_at', 'rejected_at', 'reject_reason',
                       'cancelled_at', 'cancel_reason', 'cancelled_by', 'no_show_at'] then
      raise exception '마사지사는 예약 상태만 바꿀 수 있습니다: %', array_to_string(ch, ', ') using errcode = '42501';
    end if;
    if old.status in ('cancelled', 'completed', 'no_show') then
      raise exception '이미 끝난 예약은 바꿀 수 없습니다.' using errcode = '42501';
    end if;
    -- 예약 시각 전에는 수락·출발만 (2026-12-06): 수락 1분 만에 완료를 누른 일이 있었다.
    -- 도착(진행 중)은 예약 30분 전부터, 완료는 예약·수락 중 늦은 시각 + 30분부터.
    if new.status is distinct from old.status then
      if new.status = 'in_progress' and now() < old.scheduled_at - interval '30 minutes' then
        raise exception '예약 시각 30분 전부터 도착을 누를 수 있습니다.' using errcode = '42501', hint = 'too_early_arrive';
      end if;
      if new.status = 'completed'
         and now() < greatest(old.scheduled_at, coalesce(old.accepted_at, old.scheduled_at)) + interval '30 minutes' then
        raise exception '예약 시각(늦게 수락했으면 수락 시각)에서 30분이 지나야 완료를 누를 수 있습니다.' using errcode = '42501', hint = 'too_early_complete';
      end if;
    end if;
    -- 기록 시각은 비어 있을 때 한 번만 찍고, 값은 서버 시각으로 한다(지우기·되돌리기 금지)
    foreach ts in array array['accepted_at', 'completed_at', 'rejected_at', 'cancelled_at', 'no_show_at'] loop
      if ts = any(ch) and ((to_jsonb(old) ->> ts) is not null or (to_jsonb(new) ->> ts) is null) then
        raise exception '기록된 시각은 지우거나 바꿀 수 없습니다: %', ts using errcode = '42501';
      end if;
    end loop;
    if 'accepted_at'  = any(ch) then new.accepted_at  := now(); end if;
    if 'completed_at' = any(ch) then new.completed_at := now(); end if;
    if 'rejected_at'  = any(ch) then new.rejected_at  := now(); end if;
    if 'cancelled_at' = any(ch) then new.cancelled_at := now(); end if;
    if 'no_show_at'   = any(ch) then new.no_show_at   := now(); end if;
    -- 수락한 뒤 '갈 수 없어요' (2026-11-19): 사유 필수, 누가 취소했는지는 서버가 정한다
    if new.status = 'cancelled' and old.status in ('confirmed', 'on_the_way') then
      if coalesce(btrim(new.cancel_reason), '') = '' then
        raise exception '못 가는 이유를 적어 주세요.' using errcode = '42501';
      end if;
      new.cancelled_by := 'provider';
      new.cancelled_at := now();
    elsif 'cancelled_by' = any(ch) then
      raise exception '취소한 사람은 바꿀 수 없습니다.' using errcode = '42501';
    end if;
    return new;
  end if;

  -- 손님: 취소와 결제 수단·쿠폰 선택만
  if old.customer_id = uid then
    if not ch <@ array['status', 'cancelled_at', 'cancel_reason', 'cancelled_by',
                       'payment_method', 'coupon_id', 'discount_vnd'] then
      raise exception '손님은 예약 취소와 결제 수단·쿠폰 선택만 할 수 있습니다: %', array_to_string(ch, ', ')
        using errcode = '42501';
    end if;
    if ch && array['status', 'cancelled_at', 'cancel_reason', 'cancelled_by'] then
      if new.status <> 'cancelled' or old.status not in ('requested', 'confirmed') then
        raise exception '대기·확정 상태의 예약을 취소하는 것만 할 수 있습니다.' using errcode = '42501';
      end if;
      new.cancelled_at := now();      -- 취소 시각을 앞당겨 '임박 취소'를 피하지 못하게 한다
      new.cancelled_by := 'customer';
    end if;
    if ch && array['payment_method', 'coupon_id', 'discount_vnd'] then
      if old.is_paid or old.status = 'cancelled' then
        raise exception '이미 결제했거나 취소된 예약입니다.' using errcode = '42501';
      end if;
    end if;
    if ch && array['coupon_id', 'discount_vnd'] then
      if old.coupon_id is not null or new.coupon_id is null then
        raise exception '쿠폰은 한 번만 적용할 수 있습니다.' using errcode = '42501';
      end if;
      select c.discount_type, c.discount_value into cp
        from coupons c
        join user_coupons u on u.coupon_id = c.id and u.customer_id = uid and not u.is_used
       where c.id = new.coupon_id and (c.is_active or c.personal)
         and (c.valid_until is null or c.valid_until >= (now() at time zone 'Asia/Ho_Chi_Minh')::date)
         and coalesce(c.min_amount_vnd, 0) <= old.amount_vnd
       limit 1;
      if not found then
        raise exception '쓸 수 없는 쿠폰입니다.' using errcode = '42501';
      end if;
      -- 앱의 discountOf 와 같은 계산. 보낸 할인액은 믿지 않는다
      new.discount_vnd := least(old.amount_vnd,
        case when cp.discount_type = 'percent' then round(old.amount_vnd * cp.discount_value / 100.0)
             else cp.discount_value end);
    end if;
    return new;
  end if;

  raise exception '이 예약을 바꿀 권한이 없습니다.' using errcode = '42501';
end $function$;

