-- 손님 지도에 보일 마사지사 대략 위치(약 1km 칸)를 저장하고 최근 24시간 안에 갱신한 사람만 내주는 표와 함수
-- 왜 providers.lat/lng 가 아닌가 — 그 칸은 divert_provider_private 트리거가 provider_private(본인·관리자만)로 돌린다.
--   지도는 누구나 봐야 하므로 반올림한 값만 따로 둔다. 정밀 좌표는 이 표에 들어올 수 없다(함수가 round(…, 2)).
-- 쓰기: set_my_area(lat, lng) 만 — 승인된 마사지사 본인 행에만, 서버 시각으로. 표에 직접 쓰기 권한은 없다.
-- 읽기: map_providers() 만 — 승인·활동 중이고 24시간 안에 갱신한 사람의 id·칸 좌표·갱신 시각.
-- 옛 앱: 이 표와 함수를 모른다. 새로 생기기만 하므로 영향이 없다.
-- 되돌리기: drop function public.map_providers(); drop function public.set_my_area(double precision, double precision); drop table public.provider_area;

create table if not exists public.provider_area (
  provider_id uuid primary key references public.providers(id) on delete cascade,
  lat         numeric(5,2) not null,
  lng         numeric(5,2) not null,
  updated_at  timestamptz not null default now()
);
alter table public.provider_area enable row level security;
revoke all on public.provider_area from anon, authenticated;

create or replace function public.set_my_area(p_lat double precision, p_lng double precision)
returns void
language plpgsql
security definer
set search_path to 'public'
as $$
declare pid uuid;
begin
  if p_lat is null or p_lng is null or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'bad_position';
  end if;
  select id into pid from providers
   where (profile_id = auth.uid() or owner_id = auth.uid()) and application_status = 'approved'
   limit 1;
  if pid is null then raise exception 'not_provider'; end if;
  insert into provider_area as a (provider_id, lat, lng, updated_at)
  values (pid, round(p_lat::numeric, 2), round(p_lng::numeric, 2), now())
  on conflict (provider_id) do update set lat = excluded.lat, lng = excluded.lng, updated_at = now();
end $$;
revoke all on function public.set_my_area(double precision, double precision) from public, anon;
grant execute on function public.set_my_area(double precision, double precision) to authenticated;

create or replace function public.map_providers()
returns table (provider_id uuid, lat numeric, lng numeric, updated_at timestamptz)
language sql
stable
security definer
set search_path to 'public'
as $$
  select a.provider_id, a.lat, a.lng, a.updated_at
    from provider_area a
    join providers p on p.id = a.provider_id
   where p.is_active and p.application_status = 'approved'
     and a.updated_at > now() - interval '24 hours'
$$;
revoke all on function public.map_providers() from public;
grant execute on function public.map_providers() to anon, authenticated;
