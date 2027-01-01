-- 마사지사가 고른 전문 분야(specialties)대로 제공 코스(provider_services)를 채우고, 가입·승인·분야 변경 때 자동으로 맞춘다
-- 배경(2027-01-01): 승인·출근 98명 중 97명이 0건이라 상세 화면에 '등록된 서비스가 없습니다'만 뜨고 예약 버튼이 없었다.
create or replace function public.sync_provider_services()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.application_status::text <> 'approved' then return new; end if;
  delete from provider_services ps using services s
   where ps.provider_id = new.id and s.id = ps.service_id and s.category = 'massage'
     and not (s.massage_type::text = any (coalesce(new.specialties::text[], '{}')));
  insert into provider_services (provider_id, service_id)
  select new.id, s.id from services s
   where s.is_active and s.category = 'massage'
     and s.massage_type::text = any (coalesce(new.specialties::text[], '{}'))
  on conflict do nothing;
  return new;
end $$;

drop trigger if exists trg_zz_sync_provider_services on public.providers;
create trigger trg_zz_sync_provider_services
  after insert or update of specialties, application_status on public.providers
  for each row execute function public.sync_provider_services();

-- 이미 승인된 사람 채우기
insert into public.provider_services (provider_id, service_id)
select p.id, s.id
  from public.providers p
  join public.services s on s.is_active and s.category = 'massage' and s.massage_type::text = any (p.specialties::text[])
 where p.application_status::text = 'approved'
on conflict do nothing;
