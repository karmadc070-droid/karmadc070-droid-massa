-- sql/provider_area.sql 을 트랜잭션 안에서 적용해 보고 쓰기·읽기 권한을 시험한 뒤 전부 되돌린다
-- 실행: (echo 'begin;'; cat provider_area.sql; cat test_provider_area.sql) | docker exec -i massa-db psql -U postgres -d postgres -v ON_ERROR_STOP=1
-- 등장인물: P 승인·활동 중인 마사지사 Kim(023b2463…, 계정 744ddbb6…), C 마사지사가 아닌 계정(6db50378…)

-- P: 정밀 좌표를 보내도 둘째 자리까지만 남는다
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"744ddbb6-966c-4320-8c5f-d12a76dbcb12","role":"authenticated"}', true);
select public.set_my_area(21.028511, 105.854167);
do $$ begin
  insert into provider_area (provider_id, lat, lng) values ('023b2463-0a0a-435c-9009-ce2795b9c0d7', 1, 1);
  raise exception 'FAIL 1: 표에 직접 쓰기가 됐다';
exception when insufficient_privilege then raise notice 'PASS 1 표 직접 쓰기 거부';
end $$;
do $$ begin
  perform 1 from provider_area;
  raise exception 'FAIL 2: 표 직접 읽기가 됐다';
exception when insufficient_privilege then raise notice 'PASS 2 표 직접 읽기 거부';
end $$;

-- C: 마사지사가 아니면 저장할 수 없다
select set_config('request.jwt.claims', '{"sub":"6db50378-e34a-412a-8ac6-bc28ac6f30a4","role":"authenticated"}', true);
do $$ begin
  perform public.set_my_area(21.0, 105.8);
  raise exception 'FAIL 3: 마사지사가 아닌 계정이 저장했다';
exception when raise_exception then
  if sqlerrm <> 'not_provider' then raise; end if;
  raise notice 'PASS 3 마사지사 아닌 계정 거부';
end $$;

-- anon: 지도 목록은 보이고 좌표는 반올림 값이다
reset role;
set local role anon;
do $$ declare r record; begin
  select * into r from public.map_providers() where provider_id = '023b2463-0a0a-435c-9009-ce2795b9c0d7';
  if r is null then raise exception 'FAIL 4: anon 지도에 안 보인다'; end if;
  if r.lat <> 21.03 or r.lng <> 105.85 then raise exception 'FAIL 5: 반올림이 아니다 % %', r.lat, r.lng; end if;
  raise notice 'PASS 4·5 anon 지도에 보이고 좌표는 % %', r.lat, r.lng;
end $$;
do $$ begin
  perform public.set_my_area(21.0, 105.8);
  raise exception 'FAIL 6: anon 이 저장했다';
exception when insufficient_privilege then raise notice 'PASS 6 anon 저장 거부';
end $$;

-- 24시간이 지나면 지도에서 빠진다
reset role;
update provider_area set updated_at = now() - interval '25 hours';
set local role anon;
do $$ begin
  if exists (select 1 from public.map_providers()) then raise exception 'FAIL 7: 25시간 전 위치가 보인다'; end if;
  raise notice 'PASS 7 24시간 지난 위치 숨김';
end $$;

reset role;
rollback;
