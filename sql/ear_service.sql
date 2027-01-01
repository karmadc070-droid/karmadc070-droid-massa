-- 귀 청소 40분(400,000đ, GLOW 중앙값)을 마사지 메뉴 코스로 넣고, 홈뷰티의 옛 '귀청소 30분'을 내린다
-- 순서(CLAUDE.md 11): 귀 청소 카드가 들어간 앱(안드로이드·iOS)이 스토어에 풀린 뒤에 적용한다.
-- -1 을 붙이지 않고 실행한다. enum 에 넣은 값은 커밋된 뒤에야 쓸 수 있다.
--   docker exec -i massa-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 < ear_service.sql

alter type public.massage_type add value if not exists 'ear';

begin;
insert into public.services (category, massage_type, name, duration_min, price_vnd, is_active)
select 'massage', 'ear', '귀 청소 40분', 40, 400000, true
 where not exists (select 1 from public.services where massage_type = 'ear');

-- 예약이 참조할 수 있으므로 지우지 않고 내린다
update public.services set is_active = false
 where category = 'therapist_care' and name like '귀청소%';
commit;

-- 이미 귀 청소를 고른 마사지사에게 코스를 붙인다 (2027-01-01)
insert into public.provider_services (provider_id, service_id)
select p.id, s.id from public.providers p join public.services s on s.is_active and s.massage_type::text = 'ear'
 where p.application_status::text = 'approved' and 'ear' = any (p.specialties)
on conflict do nothing;

-- 확인: 활성 ear 1건(40분 400000), 활성 옛 귀청소 0건
select massage_type::text, name, duration_min, price_vnd, is_active
  from public.services where massage_type::text = 'ear' or name like '귀청소%';