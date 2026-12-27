-- 채팅 읽음 표시: messages.read_at 칸과, 대화 상대가 보낸 메시지를 읽음으로 바꾸는 함수 (2026-12-27)
-- 마사지사는 messages 를 고칠 권한(UPDATE 정책)이 없고, 손님 정책(ALL)으로 고치게 두면 본문까지 바꿀 수 있다.
-- 그래서 UPDATE 정책을 열지 않고, 대화 당사자만 '상대가 보낸 것의 read_at' 만 채우는 함수를 둔다.

alter table public.messages add column if not exists read_at timestamptz;

create or replace function public.mark_messages_read(p_customer uuid, p_provider uuid)
 returns integer
 language plpgsql
 security definer
 set search_path = public
as $function$
declare
  me uuid := auth.uid();
  n  integer := 0;
begin
  if me is null then return 0; end if;
  if me = p_customer then
    update messages set read_at = now()
     where customer_id = p_customer and provider_id = p_provider
       and sender_role = 'provider' and read_at is null;
  elsif exists (select 1 from providers pr
                 where pr.id = p_provider and (pr.profile_id = me or pr.owner_id = me)) then
    update messages set read_at = now()
     where customer_id = p_customer and provider_id = p_provider
       and sender_role = 'customer' and read_at is null;
  else
    return 0;
  end if;
  get diagnostics n = row_count;
  return n;
end;
$function$;

revoke all on function public.mark_messages_read(uuid, uuid) from public, anon;
grant execute on function public.mark_messages_read(uuid, uuid) to authenticated;
