-- 채팅 연락처 차단을 넓힌다: 해외 번호(+82 등)와 '번호 달라'는 표현까지 막는다 (2026-12-06)
-- 운영에서 마사지사가 수락 직후 "Cho e xin số liên lạc"(연락처 주세요)를 보냈다. 번호 교환은 앱 밖 직거래로 이어진다.
-- 기존 규칙(베트남 번호, 외부 메신저 이름)은 그대로 두고 아래 둘을 더한다.

create or replace function public.guard_no_contact_in_message()
 returns trigger
 language plpgsql
as $function$
declare
  body text := coalesce(new.body, '');
  low  text := lower(coalesce(new.body, ''));
begin
  -- 1) 전화번호 모양. 0 또는 +84 로 시작해 숫자 9~10개가 이어질 때.
  --    구분자(공백·점·하이픈·괄호)가 끼어 있어도 잡는다.
  --    ★ 숫자만 뽑아 붙이는 방식은 쓰지 않는다. "0 phut ... 123456789" 처럼
  --      무관한 숫자가 이어 붙어 멀쩡한 대화를 막아버린다.
  if body ~ '(\+?84|0)[\s.()-]*([0-9][\s.()-]*){8,9}[0-9]'
     -- 1-1) 해외 번호: + 로 시작하는 숫자 9개 이상, 한국 휴대폰 82 10/11/16~19 (2026-12-06)
     or body ~ '\+[\s]*[0-9]([\s.()-]*[0-9]){8,}'
     or body ~ '(^|[^0-9])82[\s.()-]*1[016-9]([\s.()-]*[0-9]){7,8}' then
    raise exception '연락처는 주고받을 수 없습니다. 예약과 결제는 앱 안에서 진행해 주세요.'
      using errcode = '42501', hint = 'contact_blocked';
  end if;

  -- 2) 외부 메신저로 빼돌리는 흔한 표현
  if low ~ '(zalo|whatsapp|telegram|kakao|viber|wechat|messenger|facebook\.com|fb\.com|m\.me/|t\.me/|wa\.me/|zalo\.me/)' then
    raise exception '외부 메신저 안내는 보낼 수 없습니다. 대화는 앱 안에서 해주세요.'
      using errcode = '42501', hint = 'contact_blocked';
  end if;

  -- 3) 번호를 달라는 표현 (베트남어·한국어·영어) (2026-12-06)
  if low ~ '(số điện thoại|số đt|\msđt\M|\msdt\M|số liên lạc|xin số|cho (em |anh |chị |mình |tôi )?số|phone number|your number|전화번호|연락처|번호 (좀|주세요|알려))' then
    raise exception '연락처는 주고받을 수 없습니다. 예약과 결제는 앱 안에서 진행해 주세요.'
      using errcode = '42501', hint = 'contact_blocked';
  end if;

  return new;
end
$function$;

