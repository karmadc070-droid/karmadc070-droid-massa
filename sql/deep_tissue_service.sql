-- 딥티슈 코스 3개 추가 (2027-01-01 사용자 승인). 마사지사 30명이 분야로 골랐는데 코스가 없었다
insert into public.services (category, massage_type, name, duration_min, price_vnd)
select 'massage', 'deep_tissue', v.n, v.d, v.p
  from (values ('딥티슈 60분', 60, 500000), ('딥티슈 90분', 90, 600000), ('딥티슈 120분', 120, 700000)) v(n, d, p)
 where not exists (select 1 from public.services s where s.massage_type = 'deep_tissue' and s.duration_min = v.d and s.is_active);
