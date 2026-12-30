-- 방문 미확인 7일 예약 제한을 없앤다 (2026-12-30 사용자 결정: 고객 유치가 우선). 10분 미확인 자동 취소는 그대로 둔다
create or replace function public.cancel_unconfirmed_bookings()
 returns integer language plpgsql security definer set search_path to ''
as $function$
declare n integer;
begin
  update public.bookings bk
     set status = 'cancelled', cancelled_at = now(), cancelled_by = 'no_confirm', cancel_reason = '손님 방문 확인 없음'
   where bk.status = 'confirmed' and bk.needs_confirm and bk.customer_confirmed_at is null
     and bk.accepted_at < now() - interval '10 minutes'
     -- 수락 뒤에 채팅으로 말을 건 손님은 연락이 되는 사람이므로 취소하지 않는다
     and not exists (select 1 from public.messages m
                      where m.customer_id = bk.customer_id and m.provider_id = bk.provider_id
                        and m.sender_role = 'customer' and m.created_at >= bk.accepted_at);
  get diagnostics n = row_count;
  return n;
end $function$;

-- 제한 안내 문구에서도 방문 미확인을 뺀다
do $p$
declare d text := pg_get_functiondef('public.guard_booking_write()'::regprocedure);
begin
  if position('최근 취소·노쇼·방문 미확인이 누적되어' in d) = 0 then raise exception '바꿀 문장이 없음'; end if;
  execute replace(d, '최근 취소·노쇼·방문 미확인이 누적되어', '최근 임박 취소·노쇼가 누적되어');
end $p$;
