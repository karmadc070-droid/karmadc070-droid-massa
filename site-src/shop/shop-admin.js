// 쇼핑몰 첫 화면에서 관리자에게만 '쇼핑몰 공급업체'(업체·견적) 관리 칸을 보여 주는 모듈
// 손님 화면에는 아무것도 만들지 않는다. /admin 에서 로그인한 세션(같은 주소의 localStorage)이 있을 때만
// supabase 를 불러오고, admin_dashboard 를 통과해야(= is_admin) 칸을 그린다. 데이터는 RLS(is_admin)가 다시 막는다.
const URL_ = 'https://api.massaviet.com';
const KEY = 'eyJhbGciOiAiSFMyNTYiLCAidHlwIjogIkpXVCJ9.eyJyb2xlIjogImFub24iLCAiaXNzIjogInN1cGFiYXNlIiwgImlhdCI6IDE3ODc0NTg4OTMsICJleHAiOiAyMTAyODE4ODkzfQ.7taJaAzxPRIkd0PeC5qnuacficFnazkBN54ttblUv-o';

let token = null;
try { token = localStorage.getItem('sb-api-auth-token'); } catch (e) { /* 저장소를 못 쓰면 손님 화면 그대로 */ }
if (token) start();

async function start() {
  const { createClient } = await import('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm');
  const sb = createClient(URL_, KEY, { auth: { flowType: 'pkce', detectSessionInUrl: false, persistSession: true } });
  const { data: { session } } = await sb.auth.getSession();
  if (!session) return;
  const { error: notAdmin } = await sb.rpc('admin_dashboard', { p_bucket: 'day', p_periods: 1 });
  if (notAdmin) return;

  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g,
    c => ({ '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;' }[c]));
  const num = (n) => Number(n || 0).toLocaleString('ko-KR');
  const vnd = (n) => Number(n || 0).toLocaleString('ko-KR') + '₫';

  const box = $('sup-admin');
  // 크롬 자동 번역이 한국어 관리 칸을 다시 번역해 버리지 않게 막는다(예전 HTML 이 캐시돼 있어도 적용되도록 여기서도 건다)
  box.setAttribute('translate', 'no'); box.classList.add('notranslate');
  box.innerHTML = `
    <h3>쇼핑몰 공급업체 <small>관리자에게만 보입니다</small></h3>
    <p class="note" id="sup-note"></p>
    <div class="tools">
      <input id="supname" placeholder="업체 이름">
      <input id="supcontact" placeholder="연락처 (Zalo·전화)">
      <input id="suparea" placeholder="지역">
      <input id="supitems" placeholder="품목 box,bag,sticker,carry_bag">
      <input id="supnote" placeholder="특징·메모">
      <button id="supnew">업체 추가</button>
    </div>
    <div id="sup"></div>
    <h3>견적</h3>
    <div class="tools">
      <select id="qsup"></select>
      <select id="qitem"><option value="box">박스</option><option value="bag">비닐 봉투</option><option value="sticker">스티커</option><option value="carry_bag">쇼핑백</option></select>
      <input id="qspec" placeholder="규격 (예: 20x15x5)">
      <input id="qqty" placeholder="수량">
      <input id="qprice" placeholder="단가 ₫">
      <input id="qmoq" placeholder="최소주문">
      <input id="qlead" placeholder="납기(일)">
      <input id="qship" placeholder="배송비 ₫">
      <input id="qnote" placeholder="메모">
      <button id="qnew">견적 추가</button>
    </div>
    <div id="supq"></div>`;
  box.hidden = false;

  // ── 쇼핑몰 공급업체 (2026-12-02, /admin 에서 옮겨 옴) ──
  // 세트 포장용 박스 S 20x15x5 · M 20x15x10 · L 30x20x10 · XL 35x25x15, 봉투 25x35 · 28x42 · 32x45 · 38x52,
  // 스티커 원형 3cm · 5cm · 사각 8x5cm, 쇼핑백(종이 크라프트·부직포·손잡이 비닐) 22x10x28 · 32x12x40 · 42x16x45 견적을 업체별로 모은다.
  const SUP_ST = { requested:'견적 요청', quoted:'견적 받음', active:'거래 중', hold:'보류' };
  const SUP_ITEM = { box:'박스', bag:'비닐 봉투', sticker:'스티커', carry_bag:'쇼핑백' };
  async function loadSups() {
    const list = $('sup'); list.innerHTML = '<div class="empty">불러오는 중…</div>';
    const [s, q] = await Promise.all([
      sb.from('shop_supplier').select('*').order('created_at'),
      sb.from('shop_supplier_quote').select('*').order('item').order('spec').order('unit_price_vnd')]);
    if (s.error || q.error) { list.innerHTML = '<div class="empty">불러오지 못했습니다 — ' + esc((s.error || q.error).message) + '</div>'; return; }
    const sups = s.data || [];
    const name = Object.fromEntries(sups.map(x => [x.id, x.name]));
    $('sup-note').innerHTML = `업체 <b>${num(sups.length)}곳</b> · 견적 <b>${num(q.data.length)}건</b>`;
    $('qsup').innerHTML = sups.map(x => `<option value="${esc(x.id)}">${esc(x.name)}</option>`).join('');
    list.innerHTML = '<div class="scroll"><table><thead><tr><th>업체</th><th>품목</th><th>연락처</th>'
      + '<th>지역</th><th>특징</th><th>상태</th></tr></thead><tbody>'
      + sups.map(x => `<tr><td><b>${esc(x.name)}</b></td>
          <td>${esc((x.items || []).map(i => SUP_ITEM[i] || i).join(', '))}</td>
          <td>${esc(x.contact || '-')}</td><td>${esc(x.area || '-')}</td><td>${esc(x.note || '-')}</td>
          <td><select data-supst="${esc(x.id)}">${Object.entries(SUP_ST).map(([k, v]) =>
            `<option value="${k}"${k === x.status ? ' selected' : ''}>${v}</option>`).join('')}</select></td></tr>`).join('')
      + '</tbody></table></div>';
    $('supq').innerHTML = q.data.length ? '<div class="scroll"><table><thead><tr><th>품목</th><th>규격</th>'
      + '<th>업체</th><th>수량</th><th>단가</th><th>최소주문</th><th>납기</th><th>배송비</th><th>메모</th><th>받은 날</th></tr></thead><tbody>'
      + q.data.map(r => `<tr><td>${esc(SUP_ITEM[r.item])}</td><td>${esc(r.spec)}</td><td>${esc(name[r.supplier_id] || '-')}</td>
          <td>${r.qty == null ? '-' : num(r.qty)}</td><td>${r.unit_price_vnd == null ? '-' : esc(vnd(r.unit_price_vnd))}</td>
          <td>${r.moq == null ? '-' : num(r.moq)}</td><td>${r.lead_days == null ? '-' : num(r.lead_days) + '일'}</td>
          <td>${r.ship_vnd == null ? '-' : esc(vnd(r.ship_vnd))}</td><td>${esc(r.note || '-')}</td><td>${esc(r.quoted_at)}</td></tr>`).join('')
      + '</tbody></table></div>' : '<div class="empty">받은 견적이 없습니다. 페이스북 견적 글(2026-12-02)에 답이 오면 위에서 추가하세요.</div>';
  }
  box.addEventListener('change', async (e) => {
    const st = e.target.closest('[data-supst]');
    if (!st) return;
    const { error } = await sb.from('shop_supplier').update({ status: st.value }).eq('id', st.dataset.supst);
    if (error) { alert('실패 — ' + error.message); loadSups(); }
  });
  box.addEventListener('click', async (e) => {
    const n = id => { const v = ($(id).value || '').replace(/[^\d]/g, ''); return v ? Number(v) : null; };
    if (e.target.id === 'supnew') {
      const nm = ($('supname').value || '').trim();
      if (!nm) { alert('업체 이름을 적어 주세요.'); return; }
      const items = ($('supitems').value || '').split(',').map(x => x.trim()).filter(x => SUP_ITEM[x]);
      const { error } = await sb.from('shop_supplier').insert({ name: nm, items, contact: $('supcontact').value.trim() || null,
        area: $('suparea').value.trim() || null, note: $('supnote').value.trim() || null });
      if (error) { alert('실패 — ' + error.message); return; }
      ['supname', 'supcontact', 'suparea', 'supitems', 'supnote'].forEach(id => { $(id).value = ''; });
      loadSups();
    } else if (e.target.id === 'qnew') {
      const spec = ($('qspec').value || '').trim();
      if (!$('qsup').value || !spec) { alert('업체와 규격을 적어 주세요.'); return; }
      const { error } = await sb.from('shop_supplier_quote').insert({ supplier_id: $('qsup').value, item: $('qitem').value, spec,
        qty: n('qqty'), unit_price_vnd: n('qprice'), moq: n('qmoq'), lead_days: n('qlead'), ship_vnd: n('qship'), note: $('qnote').value.trim() || null });
      if (error) { alert('실패 — ' + error.message); return; }
      ['qspec', 'qqty', 'qprice', 'qmoq', 'qlead', 'qship', 'qnote'].forEach(id => { $(id).value = ''; });
      loadSups();
    }
  });
  loadSups();
}
