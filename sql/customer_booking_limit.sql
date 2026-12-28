-- 손님 예약 제한: 진행 중 예약은 한 번에 1건, 탈퇴 후 재가입해도 최근 30일 취소·노쇼 이력 유지 (2026-12-29)

-- 1) 탈퇴한 손님의 취소·노쇼 이력. 전화번호·이메일은 저장하지 않고 되돌릴 수 없는 해시만 둔다. 30일 뒤 지운다.
create table if not exists public.penalty_carry (
  id            bigint generated always as identity primary key,
  id_hashes     text[] not null,
  late_at       timestamptz[] not null default '{}',  -- 임박 취소·노쇼가 난 예약의 생성 시각
  no_show_at    timestamptz[] not null default '{}',  -- 그중 노쇼
  blocked_until timestamptz,
  restored_to   uuid references public.profiles(id) on delete set null,
  expires_at    timestamptz not null
);
create table if not exists public.penalty_salt (one boolean primary key default true check (one), salt text not null);
insert into public.penalty_salt (salt) values (encode(extensions.gen_random_bytes(32), 'hex')) on conflict do nothing;
alter table public.penalty_carry enable row level security;
alter table public.penalty_salt  enable row level security;
revoke all on public.penalty_carry, public.penalty_salt from public, anon, authenticated;

-- 같은 사람인지 볼 때 쓰는 해시: 로그인 계정(애플·구글 고유 번호), 이메일, 전화번호
create or replace function public.customer_id_hashes(p_customer uuid)
returns text[] language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(distinct encode(extensions.hmac(v.k, s.salt, 'sha256'), 'hex')), '{}')
    from public.penalty_salt s cross join (
      select i.provider || ':' || (i.identity_data ->> 'sub') as k
        from auth.identities i where i.user_id = p_customer and i.provider <> 'email'
      union all
      select 'email:' || lower(u.email) from auth.users u where u.id = p_customer and u.email <> ''
      union all
      -- 84xxxxxxxxx 와 0xxxxxxxxx 를 같게 보려고 끝 9자리만 쓴다
      select 'phone:' || right(regexp_replace(p.phone, '\D', '', 'g'), 9)
        from public.profiles p
       where p.id = p_customer and length(regexp_replace(p.phone, '\D', '', 'g')) >= 9
    ) v where v.k is not null
$$;
revoke all on function public.customer_id_hashes(uuid) from public, anon, authenticated;

-- 탈퇴(프로필 삭제) 직전에 이력을 남긴다. 남길 이력이 없으면 아무것도 저장하지 않는다.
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
     and (b.no_show_at is not null
          or (b.cancelled_at is not null and coalesce(b.cancelled_by, '') not in ('expired', 'provider')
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
revoke all on function public.keep_penalty_on_delete() from public, anon, authenticated;
drop trigger if exists trg_keep_penalty_on_delete on public.profiles;
create trigger trg_keep_penalty_on_delete before delete on public.profiles
  for each row execute function public.keep_penalty_on_delete();

-- 손님의 최근 30일 임박 취소·노쇼 수를 이어받은 이력까지 더해 프로필에 적는다
-- p_new_block=false 면 횟수만 이어받고 새 7일 제한은 걸지 않는다(이미 받은 제한을 또 받지 않게)
create or replace function public.apply_customer_penalty(p_customer uuid, p_new_block boolean default true)
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer; ns integer; v_block timestamptz;
begin
  select count(*) filter (where b.no_show_at is not null
                            or (b.cancelled_at is not null and coalesce(b.cancelled_by, '') not in ('expired', 'provider')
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
revoke all on function public.apply_customer_penalty(uuid, boolean) from public, anon, authenticated;

create or replace function public.refresh_customer_penalty(p_customer uuid)
returns integer language plpgsql security definer set search_path to 'public' as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if p_customer <> auth.uid()
     and not public.is_admin()
     and not exists (
       select 1 from bookings b join providers pr on pr.id = b.provider_id
        where b.customer_id = p_customer
          and (pr.profile_id = auth.uid() or pr.owner_id = auth.uid())) then
    raise exception '권한이 없습니다.' using errcode = '42501';
  end if;
  return public.apply_customer_penalty(p_customer);
end $$;

-- 관리자가 제한을 풀면 이어받은 이력도 지운다(안 지우면 다음 계산 때 되살아난다)
create or replace function public.admin_unblock_customer(p_customer uuid)
returns void language plpgsql security definer set search_path to 'public' as $$
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception '권한이 없습니다.' using errcode = '42501';
  end if;
  delete from penalty_carry where restored_to = p_customer;
  update profiles
     set booking_blocked_until = null, cancel_count = 0, no_show_count = 0
   where id = p_customer;
end $$;

-- 2) 손님이 예약을 넣을 때: 이력을 이어받고, 진행 중인 다른 예약이 있으면 막는다.
--    이름이 trg_a 로 시작해 제한 여부를 보는 trg_booking_guard 보다 먼저 돈다.
create or replace function public.guard_one_open_booking()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  -- 손님 본인이 넣는 예약만 본다. 넘겨주기(크론)·관리자 대리 입력은 통과
  if auth.uid() is null or auth.uid() <> new.customer_id or public.is_admin() then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended(new.customer_id::text, 0));

  update public.penalty_carry c set restored_to = new.customer_id
   where c.restored_to is null and c.expires_at > now()
     and c.id_hashes && public.customer_id_hashes(new.customer_id);
  if found then perform public.apply_customer_penalty(new.customer_id, false); end if;

  -- 같은 요청을 여러 마사지사에게 보낸 묶음(group_id·시각 같음)은 1건으로 본다.
  -- 아무도 안 받고 시각이 지난 신청, 약속에서 3시간 지난 예약은 끝난 것으로 본다.
  if exists (
    select 1 from public.bookings b
     where b.customer_id = new.customer_id
       and (b.group_id is distinct from new.group_id or b.scheduled_at <> new.scheduled_at)
       and ((b.status = 'requested' and b.scheduled_at > now())
            or (b.status in ('confirmed', 'on_the_way', 'in_progress')
                and b.scheduled_at > now() - interval '3 hours'))) then
    raise exception '진행 중인 예약이 있습니다. 그 예약을 마치거나 취소한 뒤 새로 예약해 주세요. · Bạn đang có một lịch đặt chưa hoàn tất. Vui lòng hoàn tất hoặc hủy lịch đó trước khi đặt lịch mới.'
      using errcode = 'P0001', hint = 'open_booking';
  end if;
  return new;
end $$;
revoke all on function public.guard_one_open_booking() from public, anon, authenticated;
drop trigger if exists trg_a_one_open_booking on public.bookings;
create trigger trg_a_one_open_booking before insert on public.bookings
  for each row execute function public.guard_one_open_booking();