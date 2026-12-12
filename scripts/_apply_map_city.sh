#!/bin/sh
# map_providers 도시 대략 위치판을 적용하고 PostgREST 스키마를 다시 읽힌 뒤 익명 호출로 확인한다
set -e
docker cp /tmp/map_providers_city.sql massa-db:/tmp/
docker exec -i massa-db psql -U postgres -v ON_ERROR_STOP=1 -f /tmp/map_providers_city.sql
echo "notify pgrst, 'reload schema';" | docker exec -i massa-db psql -U postgres
sleep 2
curl -s -X POST https://api.massaviet.com/rest/v1/rpc/map_providers -H 'Content-Type: application/json' -H "apikey: eyJhbGciOiAiSFMyNTYiLCAidHlwIjogIkpXVCJ9.eyJyb2xlIjogImFub24iLCAiaXNzIjogInN1cGFiYXNlIiwgImlhdCI6IDE3ODc0NTg4OTMsICJleHAiOiAyMTAyODE4ODkzfQ.7taJaAzxPRIkd0PeC5qnuacficFnazkBN54ttblUv-o" -d '{}' -o /tmp/mp.json -w 'http %{http_code}\n'
python3 -c "import json;d=json.load(open('/tmp/mp.json'));print('rows',len(d));print(d[:2])"
