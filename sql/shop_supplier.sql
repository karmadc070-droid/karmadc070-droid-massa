-- 쇼핑몰 포장재(박스·비닐 봉투·로고 스티커) 공급업체와 규격별 견적을 관리자만 보도록 저장한다 (2026-12-02)
create table if not exists public.shop_supplier (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  items text[] not null default '{}',          -- box / bag / sticker
  contact text,
  area text,
  note text,
  source text,
  status text not null default 'requested' check (status in ('requested','quoted','active','hold')),
  created_at timestamptz not null default now()
);
create table if not exists public.shop_supplier_quote (
  id uuid primary key default gen_random_uuid(),
  supplier_id uuid not null references public.shop_supplier(id) on delete cascade,
  item text not null check (item in ('box','bag','sticker')),
  spec text not null,                          -- 예: 20x15x5 3lớp, 25x35, 원형 3cm
  qty int,
  unit_price_vnd int,
  moq int,
  lead_days int,
  ship_vnd int,
  note text,
  quoted_at date not null default current_date
);
alter table public.shop_supplier enable row level security;
alter table public.shop_supplier_quote enable row level security;
drop policy if exists shop_supplier_admin on public.shop_supplier;
create policy shop_supplier_admin on public.shop_supplier for all to authenticated using (is_admin()) with check (is_admin());
drop policy if exists shop_supplier_quote_admin on public.shop_supplier_quote;
create policy shop_supplier_quote_admin on public.shop_supplier_quote for all to authenticated using (is_admin()) with check (is_admin());
grant select, insert, update, delete on public.shop_supplier, public.shop_supplier_quote to authenticated;

insert into public.shop_supplier (name, items, contact, area, note, source)
select * from (values
  ('Phương Thảo', '{box}'::text[], 'Zalo 0853199979', 'Hà Nội', '재고 보유, 하노이 시내 당일 배송', 'FB Mua Bán Thùng Carton 댓글 2026-11-04'),
  ('Phạm Lương', '{box}'::text[], '0982168989', 'Hà Nội', '하노이 생산 공장', 'FB Mua Bán Thùng Carton 댓글 2026-11-04'),
  ('Thanh Kiều Bao Bì', '{box}'::text[], 'Zalo 0358028586', 'Hà Nội (NV5-27 Khu nhà ở CBCS Tổng cục V-BCA)', '공장 직거래, 디자인 샘플', 'FB Mua Bán Thùng Carton 댓글 2026-11-04'),
  ('Khánh Linh (In ấn giá tại xưởng)', '{box,sticker}'::text[], '0869926390', null, '소량 인쇄, 박스·스티커·디자인', 'FB Mua Bán Thùng Carton 댓글 2026-11-04'),
  ('Thu Huyền', '{box,sticker}'::text[], 'Zalo 0373404556', null, '제작·디자인, 테스트 인쇄 무료', 'FB Mua Bán Thùng Carton 댓글 2026-11-04'),
  ('ibzalo0867581201 (처분)', '{box}'::text[], 'Zalo 0867581201', 'Hà Nội', '20x15x5 날개박스 약 2,000개 개당 1,000₫ 처분 글, 재고 확인 필요', 'FB Chợ Bao Bì Giấy 2026-09-03')
) v(name, items, contact, area, note, source)
where not exists (select 1 from public.shop_supplier);