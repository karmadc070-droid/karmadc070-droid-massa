-- 지도에 위치 허용 안 한 마사지사도 활동 도시 근처에 대략 보이게 하는 map_providers 교체 (2026-12-12)
-- 사용자 요청: 내 주변에 없어도 지도를 넓게 보면 어느 지역에 마사지사가 있는지 보여야 한다.
-- 규칙: 24시간 안에 위치를 보낸 사람은 그 칸(약 1km), 아니면 city_code 도시 중심에서 id 로 정한 고정 오프셋(큰 도시 ±2km, 그 밖 ±0.8km)만큼 떨어진 칸.
--       오프셋은 id 해시로 정해 매번 같은 자리에 나온다(실제 위치가 아님). city_code 가 표에 없는 사람은 지도에 안 나온다.
-- 옛 앱: 반환 열(provider_id, lat, lng, updated_at)이 같아 그대로 동작한다. 도시 대략 위치 줄의 updated_at 은 null.
-- 되돌리기: sql/provider_area.sql 의 map_providers 정의를 다시 실행.

create or replace function public.map_providers()
returns table (provider_id uuid, lat numeric, lng numeric, updated_at timestamptz)
language sql
stable
security definer
set search_path to 'public'
as $$
  with city(code, clat, clng, r) as (values
    ('hcmc', 10.776, 106.700, 0.02), ('hanoi', 21.028, 105.850, 0.02), ('danang', 16.060, 108.210, 0.012),
    ('khanhhoa', 12.250, 109.180, 0.008), ('hue', 16.463, 107.590, 0.008), ('bacninh', 21.186, 106.076, 0.008),
    ('hungyen', 20.646, 106.051, 0.008), ('lamdong', 11.946, 108.430, 0.008), ('nghean', 18.679, 105.681, 0.008),
    ('cantho', 10.034, 105.772, 0.008), ('tuyenquang', 21.823, 105.214, 0.008), ('gialai', 13.983, 108.000, 0.008),
    ('haiphong', 20.845, 106.688, 0.012), ('quangninh', 20.955, 107.080, 0.008), ('vungtau', 10.346, 107.084, 0.008),
    ('binhduong', 10.980, 106.650, 0.012), ('dongnai', 10.950, 106.830, 0.012), ('kiengiang', 10.012, 105.080, 0.008)
  ), live as (
    select p.id, p.city_code
      from providers p
     where p.is_active and p.application_status = 'approved'
  )
  select l.id, a.lat, a.lng, a.updated_at
    from live l join provider_area a on a.provider_id = l.id
   where a.updated_at > now() - interval '24 hours'
  union all
  select l.id,
         round((c.clat + c.r * (2 * ((('x' || substr(md5(l.id::text), 1, 8))::bit(32)::bigint & 2147483647) / 2147483647.0) - 1))::numeric, 2),
         round((c.clng + c.r * (2 * ((('x' || substr(md5(l.id::text), 9, 8))::bit(32)::bigint & 2147483647) / 2147483647.0) - 1))::numeric, 2),
         null::timestamptz
    from live l join city c on c.code = l.city_code
   where not exists (select 1 from provider_area a where a.provider_id = l.id and a.updated_at > now() - interval '24 hours')
$$;
revoke all on function public.map_providers() from public;
grant execute on function public.map_providers() to anon, authenticated;
