-- 위치를 아직 허용하지 않은 승인·활동 마사지사에게 위치 허용 재알림(area_prompt)을 넣는다 (사용자 승인 12/13, 발송 12/14 19:00 베트남)
insert into notifications (user_id, title, body, kind, provider_id)
select distinct on (u) u, 'Khách gần bạn đang tìm KTV trên bản đồ',
  'Bật vị trí trong app massa để hiện gần khách hơn và nhận thêm lịch. Chỉ hiện trong khoảng 1km, không lộ địa chỉ.',
  'area_prompt', p.id
from providers p
cross join lateral (select coalesce(p.profile_id, p.owner_id) as u) x
where p.application_status = 'approved' and p.is_active
  and u is not null
  and not exists (select 1 from provider_area pa where pa.provider_id = p.id);