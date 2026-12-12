-- map_providers 도시 대략 위치 점검 — 트랜잭션 안에서 돌리고 되돌린다
begin;
\i /tmp/map_providers_city.sql
set local role anon;
select 'T1 rows=' || count(*) || ' (approved active with known city 66 expected)' from map_providers();
select 'T2 distinct cells=' || count(distinct (lat, lng)) from map_providers();
select 'T3 hanoi rows near center=' || count(*) from map_providers() where lat between 21.00 and 21.05 and lng between 105.83 and 105.87;
select 'T4 same result twice=' || ((select array_agg(lat||','||lng order by provider_id) from map_providers()) = (select array_agg(lat||','||lng order by provider_id) from map_providers()));
reset role;
insert into provider_area(provider_id, lat, lng, updated_at) select id, 21.10, 105.70, now() from providers where is_active and application_status='approved' and city_code='hanoi' limit 1 on conflict (provider_id) do update set lat=21.10,lng=105.70,updated_at=now();
set local role anon;
select 'T5 gps overrides, rows still=' || count(*) || ' gps rows=' || count(*) filter (where updated_at is not null) || ' at 21.10,105.70=' || count(*) filter (where lat=21.10 and lng=105.70) from map_providers();
rollback;
