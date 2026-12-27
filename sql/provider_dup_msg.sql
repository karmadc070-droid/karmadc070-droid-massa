-- 같은 계정의 중복 파트너 신청을 막는 트리거에서, 이미 승인된 경우와 심사 중인 경우의 안내 문구를 나눈다
CREATE OR REPLACE FUNCTION public.block_duplicate_provider()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare n_ok int; n_wait int;
begin
  -- 살아 있는 상태가 아니면 볼 것 없다 (반려·보류 등)
  if new.application_status not in ('pending', 'approved') then
    return new;
  end if;

  -- UPDATE 는 '중복을 새로 만드는' 경우에만 본다.
  -- 이걸 안 하면 이미 같은 owner 로 묶여 있는 시드 8명을 운영 화면에서 손댈 때마다 터진다.
  -- 승인·가격수정 같은 평범한 수정은 그냥 통과해야 한다.
  if tg_op = 'UPDATE'
     and new.owner_id   is not distinct from old.owner_id
     and new.profile_id is not distinct from old.profile_id
     and old.application_status in ('pending', 'approved') then
    return new;
  end if;

  -- 같은 사람(owner_id 또는 profile_id)이 이미 살아 있는 신청을 갖고 있나 (승인/심사중 따로 센다)
  select count(*) filter (where application_status = 'approved'),
         count(*) filter (where application_status = 'pending')
    into n_ok, n_wait
  from public.providers
  where application_status in ('pending', 'approved')
    and id <> coalesce(new.id, '00000000-0000-0000-0000-000000000000'::uuid)
    and (
      (new.owner_id   is not null and owner_id   = new.owner_id) or
      (new.profile_id is not null and profile_id = new.profile_id)
    );

  if n_ok > 0 then
    raise exception '이미 승인된 파트너 등록이 있습니다. 같은 계정으로는 다시 신청할 수 없어요.'
      using errcode = '23505';
  end if;
  if n_wait > 0 then
    raise exception '이미 등록 신청이 있습니다. 심사 결과를 기다려 주세요.'
      using errcode = '23505';
  end if;
  return new;
end
$function$;
