-- 공급업체 견적 품목에 쇼핑백(종이백·부직포·손잡이 비닐백)을 추가한다 (2026-12-02)
alter table public.shop_supplier_quote drop constraint if exists shop_supplier_quote_item_check;
alter table public.shop_supplier_quote add constraint shop_supplier_quote_item_check check (item in ('box','bag','sticker','carry_bag'));