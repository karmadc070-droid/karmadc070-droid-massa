-- 마사지사 '손님 답 없음' 취소: 손님 이력에 1회로 세고, 마사지사 취소 벌점에는 넣지 않는다 (2026-12-29)
-- 수락 뒤 채팅을 보내고 10분 동안 답이 없을 때만 된다.
create or replace function public.cancel_no_reply(p_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare b public.bookings; v_first timestamptz;
begin
  select * into b from public.bookings where id = p_id for update;
  if not found or not exists (select 1 from public.providers pr
       where pr.id = b.provider_id and auth.uid() in (pr.profile_id, pr.owner_id)) then
    raise exception '권한이 없습니다.' using errcode = '42501';
  end if;
  if b.status not in ('confirmed', 'on_the_way') then
    raise exception '수락한 예약만 취소할 수 있습니다.' using errcode = 'P0001', hint = 'bad_status';
  end if;
  select min(m.created_at) into v_first from public.messages m
   where m.customer_id = b.customer_id and m.provider_id = b.provider_id
     and m.sender_role = 'provider' and m.created_at >= b.accepted_at;
  if v_first is null then
    raise exception '먼저 채팅으로 메시지를 보내 주세요.' using errcode = 'P0001', hint = 'need_message';
  end if;
  if exists (select 1 from public.messages m
              where m.customer_id = b.customer_id and m.provider_id = b.provider_id
                and m.sender_role = 'customer' and m.created_at > v_first) then
    raise exception '손님이 답장했습니다.' using errcode = 'P0001', hint = 'replied';
  end if;
  if v_first > now() - interval '10 minutes' then
    raise exception '메시지를 보낸 지 10분이 안 됐습니다.' using errcode = 'P0001', hint = 'wait_more';
  end if;
  update public.bookings
     set status = 'cancelled', cancelled_at = now(), cancelled_by = 'no_reply', cancel_reason = '손님 답 없음'
   where id = p_id;
  perform public.apply_customer_penalty(b.customer_id);
end $$;
revoke all on function public.cancel_no_reply(uuid) from public, anon;
grant execute on function public.cancel_no_reply(uuid) to authenticated;

-- 손님 이력: 답 없음 취소는 시각과 상관없이 1회로 센다 (customer_booking_limit.sql 의 두 함수에 조건 추가)
create or replace function public.keep_penalty_on_delete()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_late timestamptz[]; v_ns timestamptz[]; v_block timestamptz;
begin
  delete from public.penalty_carry where expires_at < now();
  select coalesce(array_agg(b.created_at), '{}'),
         coalesce(array_agg(b.created_at) filter (where b.no_show_at is not null), '{}')
    into v_late, v_ns
    from public.bookings b
   where b.customer_id = old.id and b.created_at >= now() - interval '30 days'
     and (b.no_show_at is not null or b.cancelled_by = 'no_reply'
          or (b.cancelled_at is not null and coalesce(b.cancelled_by, '') not in ('expired', 'provider', 'provider_waived')
              and b.scheduled_at - b.cancelled_at < interval '1 hour'));
  v_block := case when old.booking_blocked_until > now() then old.booking_blocked_until end;
  if cardinality(v_late) > 0 or v_block is not null then
    insert into public.penalty_carry (id_hashes, late_at, no_show_at, blocked_until, expires_at)
    values (public.customer_id_hashes(old.id), v_late, v_ns, v_block, now() + interval '30 days');
  end if;
  -- 이미 이어받은 이력이 있으면 다시 탈퇴해도 다음 계정이 이어받게 새 해시까지 더한다
  update public.penalty_carry
     set id_hashes = (select array_agg(distinct h) from unnest(id_hashes || public.customer_id_hashes(old.id)) h)
   where restored_to = old.id;
  return old;
end $$;
create or replace function public.apply_customer_penalty(p_customer uuid, p_new_block boolean default true)
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer; ns integer; v_block timestamptz;
begin
  select count(*) filter (where b.no_show_at is not null or b.cancelled_by = 'no_reply'
                            or (b.cancelled_at is not null and coalesce(b.cancelled_by, '') not in ('expired', 'provider', 'provider_waived')
                                and b.scheduled_at - b.cancelled_at < interval '1 hour')),
         count(*) filter (where b.no_show_at is not null)
    into n, ns
    from (select no_show_at, cancelled_at, scheduled_at, cancelled_by
            from public.bookings
           where customer_id = p_customer and created_at >= now() - interval '30 days'
           limit 200) b;
  select n  + coalesce(sum((select count(*) from unnest(c.late_at) t    where t >= now() - interval '30 days')), 0),
         ns + coalesce(sum((select count(*) from unnest(c.no_show_at) t where t >= now() - interval '30 days')), 0),
         max(c.blocked_until)
    into n, ns, v_block
    from public.penalty_carry c where c.restored_to = p_customer and c.expires_at > now();
  update public.profiles
     set cancel_count = n, no_show_count = ns,
         booking_blocked_until = case when p_new_block and n >= 5 then now() + interval '7 days'
                                      else greatest(booking_blocked_until, v_block) end
   where id = p_customer;
  return n;
end $$;

-- 알림: 손님에게 취소 이유를, 관리자에게도 알린다. 마사지사 제재는 다시 세지 않는다
do $do$
declare d text := pg_get_functiondef('public.notify_booking_event()'::regprocedure);
        k text := '  elsif new.status = ''cancelled'' and new.cancelled_by = ''provider'' and new.no_show_at is null then';
begin
  if d like '%no_reply%' then return; end if;
  if position(k in d) = 0 then raise exception '끼워 넣을 자리를 찾지 못했습니다'; end if;
  execute replace(d, k, $n$  elsif new.status = 'cancelled' and new.cancelled_by = 'no_reply' then
    -- 마사지사가 '손님 답 없음'으로 취소 (2026-12-29)
    insert into notifications (user_id, title, body, kind, booking_id)
    values (new.customer_id, '연락에 답이 없어 예약이 취소되었습니다', v_body, 'booking_cancelled', new.id);
    insert into notifications (user_id, title, body, kind, booking_id)
    select id, '테라피스트가 손님 답 없음으로 취소했습니다', v_body, 'booking_cancelled_by_provider', new.id
      from profiles where role = 'admin';
    return new;
$n$ || k);
end $do$;
