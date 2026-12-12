-- 박닌성(박장 포함) 공단 주변 프엉·사 15곳 추가 (2026-12-12, 2025-07 개편 이름)
begin;
insert into regions (code,parent_code,level,name_vi,name_ko,name_en,lat,lng,sort,is_active) values
('bacninh.kinh-bac','bacninh',2,'Kinh Bắc','낀박','Kinh Bac',21.1861,106.0763,1,true),
('bacninh.vo-cuong','bacninh',2,'Võ Cường','보끄엉','Vo Cuong',21.1700,106.0500,2,true),
('bacninh.vu-ninh','bacninh',2,'Vũ Ninh','부닌','Vu Ninh',21.2000,106.0900,3,true),
('bacninh.hap-linh','bacninh',2,'Hạp Lĩnh','합린','Hap Linh',21.1300,106.0800,4,true),
('bacninh.nam-son','bacninh',2,'Nam Sơn','남선','Nam Son',21.1500,106.1100,5,true),
('bacninh.tu-son','bacninh',2,'Từ Sơn','뜨선','Tu Son',21.1190,105.9620,6,true),
('bacninh.dong-nguyen','bacninh',2,'Đồng Nguyên','동응우옌','Dong Nguyen',21.1100,105.9800,7,true),
('bacninh.yen-phong','bacninh',2,'Yên Phong','옌퐁','Yen Phong',21.2050,105.9550,8,true),
('bacninh.que-vo','bacninh',2,'Quế Võ','꿰보','Que Vo',21.1500,106.1600,9,true),
('bacninh.phuong-lieu','bacninh',2,'Phương Liễu','프엉리에우','Phuong Lieu',21.1250,106.1300,10,true),
('bacninh.thuan-thanh','bacninh',2,'Thuận Thành','투안타인','Thuan Thanh',21.0500,106.0800,11,true),
('bacninh.viet-yen','bacninh',2,'Việt Yên','비엣옌','Viet Yen',21.2700,106.0900,12,true),
('bacninh.nenh','bacninh',2,'Nếnh','넨','Nenh',21.2450,106.0900,13,true),
('bacninh.bac-giang','bacninh',2,'Bắc Giang','박장','Bac Giang',21.2730,106.1946,14,true),
('bacninh.da-mai','bacninh',2,'Đa Mai','다마이','Da Mai',21.2850,106.2100,15,true)
on conflict (code) do nothing;
select count(*) from regions where parent_code='bacninh';
commit;
