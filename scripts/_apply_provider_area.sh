# provider_area.sql 을 운영 DB 에 적용하고 PostgREST 스키마를 다시 읽게 한다
cd /root/massa && (cat provider_area.sql; echo "notify pgrst, 'reload schema';") | docker exec -i massa-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 2>&1 | tail -3
