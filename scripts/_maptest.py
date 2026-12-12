# massa 지도 시트를 실제 서버 데이터로 열어 마사지사 핀 수와 화면 범위를 확인하는 점검 스크립트
import asyncio, sys
from playwright.async_api import async_playwright
async def run(lat, lng, shot):
    async with async_playwright() as p:
        b = await p.chromium.launch(channel='chrome')
        ctx = await b.new_context(viewport={'width': 430, 'height': 900}, geolocation={'latitude': lat, 'longitude': lng}, permissions=['geolocation'])
        pg = await ctx.new_page()
        await pg.goto('http://127.0.0.1:8771/index.html')
        await pg.wait_for_timeout(6000)
        r = await pg.evaluate(f"""async () => {{ MYPOS = {{lat:{lat}, lng:{lng}}}; await openProvMap(); await new Promise(r=>setTimeout(r,4000));
          const box=document.getElementById('provMap').getBoundingClientRect(); const all=[...document.querySelectorAll('#provMap .mp-pin')]; const vis=all.filter(e=>{{const r=e.getBoundingClientRect();return r.right>box.left&&r.left<box.right&&r.bottom>box.top&&r.top<box.bottom}}); return {{pins: all.length, visible: vis.length, labels: vis.slice(0,4).map(e=>e.textContent), hint: document.getElementById('provMapHint').textContent}} }}""")
        print(lat, lng, r)
        await pg.screenshot(path=shot)
        await b.close()
async def main():
    await run(37.56, 126.97, r'C:\Users\user\Claude\Projects\massa\_map_seoul.png')
    await run(21.03, 105.85, r'C:\Users\user\Claude\Projects\massa\_map_hanoi.png')
asyncio.run(main())
