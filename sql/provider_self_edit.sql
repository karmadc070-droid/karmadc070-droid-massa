-- 마사지사가 앱에서 제공 서비스·활동 지역도 직접 고칠 수 있게 guard_provider_write 의 허용 항목을 늘린다 (2027-01-01 사용자 요청)
-- 제공 서비스를 바꾸면 trg_zz_sync_provider_services 가 예약 가능한 코스를 맞춘다.
do $$
declare src text := pg_get_functiondef('public.guard_provider_write'::regproc);
        old1 text := '''application_status'', ''reject_reason'', ''auto_duty'', ''auto_on'', ''auto_off''] then';
        old2 text := '   if ch && array[''application_status'', ''reject_reason'']';
begin
  if src like '%''specialties''%' then raise notice '이미 적용됨'; return; end if;
  if position(old1 in src) = 0 then raise exception '허용 목록을 찾지 못했다'; end if;
  src := replace(src, old1, '''application_status'', ''reject_reason'', ''auto_duty'', ''auto_on'', ''auto_off'',
                     ''specialties'', ''city_code'', ''ward_codes''] then');
  src := replace(src, '  if ch && array[''application_status'', ''reject_reason'']',
'  if ''specialties'' = any(ch) and (coalesce(cardinality(new.specialties), 0) = 0
      or not new.specialties::text[] <@ (case when new.kind::text = ''therapist'' then array[''nail'', ''wax'', ''exfoliation'']
           else array[''aroma'', ''swedish'', ''thai'', ''deep_tissue'', ''hot_stone'', ''ear''] end)) then
    raise exception ''제공 서비스를 하나 이상 목록에서 골라 주세요.'' using errcode = ''42501'';
  end if;
  if ''photo_urls'' = any(ch) and cardinality(new.photo_urls) > 5 then
    raise exception ''사진은 5장까지 올릴 수 있습니다.'' using errcode = ''42501'';
  end if;
  if ch && array[''application_status'', ''reject_reason'']');
  if src not like '%photo_urls'' = any(ch)%' then raise exception '검사 줄을 넣지 못했다'; end if;
  execute src;
end $$;
