-- 지난 자동 완료 예약에 auto_completed 를 표시한다 (2026-12-06). /var/log/massa_expire.log 의 실행 시각과 completed_at 이 맞는 것만.
-- 매시 실행은 같은 문장의 now() 라 정확히 같고, 자정 실행은 date 뒤 몇 초 안에 찍힌다.
update public.bookings set auto_completed = true
 where status = 'completed' and not auto_completed and (
   completed_at between '2026-11-01T02:00:01+09:00'::timestamptz and '2026-11-01T02:00:01+09:00'::timestamptz + interval '30 seconds'
   or completed_at between '2026-11-02T02:00:01+09:00'::timestamptz and '2026-11-02T02:00:01+09:00'::timestamptz + interval '30 seconds'
   or completed_at between '2026-11-06T02:00:01+09:00'::timestamptz and '2026-11-06T02:00:01+09:00'::timestamptz + interval '30 seconds'
   or completed_at between '2026-11-09T02:00:01+09:00'::timestamptz and '2026-11-09T02:00:01+09:00'::timestamptz + interval '30 seconds'
   or completed_at between '2026-11-11T02:00:01+09:00'::timestamptz and '2026-11-11T02:00:01+09:00'::timestamptz + interval '30 seconds'
   or completed_at between '2026-11-12T02:00:01+09:00'::timestamptz and '2026-11-12T02:00:01+09:00'::timestamptz + interval '30 seconds'
   or completed_at between '2026-11-14T02:00:01+09:00'::timestamptz and '2026-11-14T02:00:01+09:00'::timestamptz + interval '30 seconds'
   or completed_at = '2026-11-18 19:07:01.307191+00'::timestamptz
   or completed_at = '2026-11-21 02:07:01.687184+00'::timestamptz
   or completed_at = '2026-11-21 06:07:02.33662+00'::timestamptz
   or completed_at = '2026-11-21 08:07:01.774091+00'::timestamptz
   or completed_at = '2026-11-21 14:07:01.654513+00'::timestamptz
   or completed_at between '2026-11-22T02:00:01+09:00'::timestamptz and '2026-11-22T02:00:01+09:00'::timestamptz + interval '30 seconds'
   or completed_at = '2026-11-22 15:07:01.863333+00'::timestamptz
   or completed_at = '2026-11-22 16:07:01.86276+00'::timestamptz
   or completed_at = '2026-11-22 20:07:01.276833+00'::timestamptz
   or completed_at = '2026-11-24 16:07:01.616259+00'::timestamptz
   or completed_at = '2026-11-26 19:07:01.761015+00'::timestamptz
   or completed_at = '2026-11-27 11:07:01.718316+00'::timestamptz
   or completed_at = '2026-12-05 18:07:02.340837+00'::timestamptz
   or completed_at = '2026-12-06 06:07:02.25643+00'::timestamptz
 );
