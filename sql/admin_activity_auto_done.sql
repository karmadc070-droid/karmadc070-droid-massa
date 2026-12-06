-- 마사지사 활동: '완료'는 마사지사·관리자가 끝낸 것만, 매시 자동 완료는 auto_done 으로 따로 센다 (2026-12-06)
CREATE OR REPLACE FUNCTION public.admin_provider_activity()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  out_rows jsonb;
begin
  if not exists (select 1 from profiles where id = auth.uid() and role = 'admin') then
    raise exception '관리자만 조회할 수 있습니다.' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(r order by r->>'name'), '[]'::jsonb) into out_rows
  from (
    select jsonb_build_object(
      'id',        pr.id,
      'name',      pr.display_name,
      'city',      (select rg.name_ko from regions rg where rg.code = pr.city_code),
      'is_active', pr.is_active,
      -- 받을 수 있는 기기가 없으면 수락률을 탓할 수 없다.
      'devices',   (select count(*) from push_tokens t
                     where t.user_id = coalesce(pr.profile_id, pr.owner_id)),
      'got',       coalesce(b.got, 0),
      'accepted',  coalesce(b.accepted, 0),
      'rejected',  coalesce(b.rejected, 0),
      'completed', coalesce(b.completed, 0),
      'auto_done', coalesce(b.auto_done, 0),
      'cancelled', coalesce(b.cancelled, 0),
      -- 받은 게 없으면 비율은 null 이다. 0% 로 적으면 안 받은 사람과
      -- 받고도 안 한 사람이 같아 보인다.
      'accept_rate', case when coalesce(b.got,0) = 0 then null
                          else round(100.0 * b.accepted / b.got) end,
      -- 평균 수락 시간(초). 손님은 이 숫자만큼 기다린다.
      'accept_sec', b.accept_sec,
      'last_got',   b.last_got,
      -- 앱 방문. app_visit.user_id 는 2026-10-20 에 생겼으므로 그 전 기록은 없다.
      -- 하루 한 기기에 한 줄이라 '며칠 들어왔나' 에 가깝다. 횟수가 아니다.
      'visit_days', coalesce(v.days, 0),
      'last_visit', v.last_visit,
      -- 마지막 접속 시각 (2026-10-22). 앱을 열어 두면 로그인 세션이 갱신되므로(auth.sessions.updated_at)
      -- app_visit 이 없던 10-20 이전 사람도 시각이 나온다. 세션·로그인·방문 중 가장 늦은 것.
      'last_seen', greatest(v.last_at, ss.last_at, ss.signin_at)
    ) as r
    from providers pr
    left join lateral (
      select count(*)                                              as got,
             count(*) filter (where x.accepted_at  is not null)    as accepted,
             count(*) filter (where x.rejected_at  is not null)    as rejected,
             count(*) filter (where x.completed_at is not null and not x.auto_completed) as completed,
             count(*) filter (where x.completed_at is not null and x.auto_completed)     as auto_done,
             count(*) filter (where x.cancelled_by = 'provider')   as cancelled,
             round(avg(extract(epoch from (x.accepted_at - x.created_at)))
                   filter (where x.accepted_at is not null))::int  as accept_sec,
             max(x.created_at)                                     as last_got
      from bookings x
      where x.provider_id = pr.id
    ) b on true
    left join lateral (
      select count(*)::int     as days,
             max(a.visit_date) as last_visit,
             max(a.created_at) as last_at
      from app_visit a
      where a.user_id = coalesce(pr.profile_id, pr.owner_id)
    ) v on true
    left join lateral (
      select (select max(se.updated_at) from auth.sessions se
               where se.user_id = coalesce(pr.profile_id, pr.owner_id)) as last_at,
             (select u.last_sign_in_at from auth.users u
               where u.id = coalesce(pr.profile_id, pr.owner_id))     as signin_at
    ) ss on true
    where pr.application_status = 'approved'
  ) s;

  return jsonb_build_object(
    'rows', out_rows,
    -- 전체 합계. 개인별로 0 이어도 전체가 0 인지 한 사람만 0 인지 바로 보인다.
    'total', (select jsonb_build_object(
                'got',       count(*),
                'accepted',  count(*) filter (where accepted_at  is not null),
                'completed', count(*) filter (where completed_at is not null and not auto_completed),
                'auto_done', count(*) filter (where completed_at is not null and auto_completed))
              from bookings)
  );
end;
$function$;
