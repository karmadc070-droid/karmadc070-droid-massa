# 모든 화면을 가짜 자료로 그려 놓고 vi/en/zh/ja 에서 한글이 남는지 찾는 시험
import json,os,sys
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
from playwright.sync_api import sync_playwright
html=open(ROOT+'/index.html',encoding='utf-8').read()
svc=json.load(open(ROOT+'/scripts/i18n_services.json',encoding='utf-8'))
srv=[l.strip() for l in open(ROOT+'/scripts/i18n_server_texts.txt',encoding='utf-8') if l.strip()]
fake=r'''
const U='u1',now=Date.now(),iso=h=>new Date(now+h*36e5).toISOString();
const P={id:'p1',profile_id:'u9',kind:'masseur',display_name:'Linh',photo_url:null,photo_urls:[],bio:'hi',phone:'0333',service_area:'Quan 1',specialties:['aroma','thai'],city_code:'hcmc',ward_codes:['hcmc.tan-my'],base_district:'Quận 1',is_active:true,application_status:'approved',review_count:3,rating:4.9,languages:['ko','vi'],korean_popular:true,is_verified:true,credential_verified:true,gender:'female',video_url:'https://x.y/v',business_hours:null,created_at:iso(-50)};
const P2={...P,id:'p2',kind:'therapist',display_name:'Hoa',specialties:['nail','wax','ear'],is_active:false}, P3={...P,id:'p3',display_name:'Nga',application_status:'rejected',reject_reason:'photo'}, P4={...P,id:'p4',display_name:'Mai',application_status:'pending'};
const SV=window.__svc.map((n,i)=>({id:'s'+i,name:n,category:/왁싱|네일|큐어|각질|스크럽|귀/.test(n)?'beauty':'massage',service_type:['aroma','swedish','thai','deep_tissue','hot_stone','nail','wax'][i%7],duration_min:+(n.match(/(\d+)분/)||[0,60])[1],price_vnd:450000,base_price_vnd:450000,is_active:true}));
const st=['requested','confirmed','on_the_way','in_progress','completed','completed','cancelled','no_show','cancelled'];
const BK=st.map((s,i)=>({id:'b'+i,booking_no:'MS-'+i,status:s,customer_id:U,provider_id:i==1?null:'p1',scheduled_at:iso(i<4?2+i:-30),created_at:iso(-1),accepted_at:iso(-0.05),amount_vnd:450000,hotel_name:'Lotte',room_number:'1',is_paid:i==4,payment_method:'cash',needs_confirm:i==0,services:SV[i%SV.length],providers:i==1?null:P,cancelled_by:i==6?'no_confirm':i==8?'customer':null,cancel_reason:i==8?'일정이 변경되었어요':null,front_desk_note:'로비에서 만나 함께 올라갑니다',completed_at:iso(-20),customer_confirmed_at:i==2?iso(-1):null}));
const CP=[{id:'c1',title:'신규 가입 10% 할인',discount_type:'percent',discount_value:10,min_amount_vnd:300000,valid_until:'2027-12-31'},{id:'c2',title:'5만동 즉시 할인',discount_type:'fixed',discount_value:50000,valid_until:null},{id:'c3',title:'해피아워 20% 할인',discount_type:'percent',discount_value:20,min_amount_vnd:0}];
const ST=[['귀 청소·두피 케어','귀 청소 — 1회용 소독 도구·내시경 화면 제공','위생 인증'],['스킨·네일·속눈썹','수분 집중 스킨케어 첫 이용','지역 인기'],['귀 청소·두피 케어','두피 진단 무료 + 어깨 마사지 포함','지역 인기'],['스킨·네일·속눈썹','젤 네일 + 케어 세트','지역 인기'],['골프','시내 최근접 27홀·야간 라운딩','지역 인기'],['모텔','장기 투숙 주·월 단위 할인','가성비'],['왁싱·제모','1회용 위생 키트·여성 전용룸','위생 인증'],['호텔','마싸 제휴 — 객실 출장 마사지 가능','제휴']].map((x,i)=>({id:'t'+i,category:x[0],name:i==7?'롯데호텔 하노이':'Store '+i,district:['바딘','호안끼엠','롱비엔','미딩'][i%4],deal_text:x[1],badges:[x[2]],rating:4.5,view_count:100,review_count:3,distance_km:1.2}));
const NT=window.__srv.slice(0,27).map((t,i)=>({id:'n'+i,user_id:U,title:t,body:'MS-1 · 01/02 20:00'+(i==17?' · 일정이 변경되었어요':''),kind:'booking_x',created_at:iso(-i*5)}));
const D={providers:()=>window.__prov?[{...P,profile_id:U},{...P3,profile_id:U},{...P4,profile_id:U}]:[P,P2],services:()=>SV,bookings:()=>BK,coupons:()=>CP,user_coupons:()=>[{coupon_id:'c1',is_used:true,coupons:CP[0]},{coupon_id:'c2',is_used:false,coupons:CP[1]}],stores:()=>ST,notifications:()=>NT,
 reviews:()=>[1,2,3].map(i=>({id:'r'+i,provider_id:'p1',customer_id:'12',rating:5,rating_kindness:5,rating_cleanliness:4,rating_price:3,rating_skill:5,revisit:true,comment:'kind nice clean 친절 비싸 늦',created_at:iso(-50)})),
 profiles:()=>[{id:U,full_name:window.__noname?'':'Kun',phone:'0333',gender:'남성',nationality:'미국령 해외 제도',role:window.__role||'customer',terms_agreed_at:iso(-9),privacy_agreed_at:iso(-9),terms_version:'1'}],
 safety_alerts:()=>[{kind:'sos',status:'handled',created_at:iso(-3)},{kind:'share',status:'new',created_at:iso(-3)}],app_settings:()=>[{key:'bank',value:{bank:'VCB',account:'12',holder:'A'}}],
 provider_services:()=>SV.slice(0,40).map(s=>({provider_id:'p1',service_id:s.id,services:s})),favorites:()=>[{provider_id:'p1',providers:P}],
 regions:()=>[{code:'hcmc',level:1,name_vi:'TP.HCM',name_ko:'호치민',name_en:'HCMC'},{code:'hcmc.tan-my',parent_code:'hcmc',level:2,name_vi:'Tân Mỹ',name_ko:'떤미',name_en:'Tan My'}]};
function Q(t){let one=false;const px=new Proxy({},{get(o,k){if(k==='then')return(r,j)=>{const d=(D[t]||(()=>[]))();return Promise.resolve({data:one?(d[0]||null):d,error:null,count:d.length}).then(r,j)};return()=>{if(k==='single'||k==='maybeSingle')one=true;return px}}});return px}
const R={provider_booking_customers:()=>BK.map(b=>({booking_id:b.id,name:'Kun',nationality:'미국',gender:'남성',visits:2,no_shows:1,late_cancels:1})),chats_opened:()=>['p1'],my_referral:()=>({code:'ABC123',invited:3,rewarded:1,cap_count:10,earned_vnd:100000,pending_vnd:100000,can_enter:true})};
const sess={user:{id:U,email:'a@b.c',user_metadata:{}}};
export function createClient(){return{from:Q,rpc:async(n)=>({data:R[n]?R[n]():null,error:null}),functions:{invoke:async()=>({data:null,error:null})},channel(){const c={on(){return c},subscribe(){return c}};return c},removeChannel(){},
 auth:{getSession:async()=>({data:{session:sess}}),getUser:async()=>({data:{user:sess.user}}),onAuthStateChange(){return{data:{subscription:{unsubscribe(){}}}}}},
 storage:{from:()=>({getPublicUrl:p=>({data:{publicUrl:'x'}})})}}}
'''
LEFT=r'''()=>{const o=new Set();const w=document.createTreeWalker(document.body,4);for(let n=w.nextNode();n;n=w.nextNode()){const p=n.parentElement;if(/SCRIPT|STYLE/.test(p.tagName)||p.closest('.pf-rev-comment,.langsw,.langbar,#langOv .locrow,#scratch,#dbStatus'))continue;if(/[가-힣]/.test(n.nodeValue))o.add((p.closest('.screen')||p.closest('[id]')||p).id+' | '+n.nodeValue.trim().slice(0,110))}
document.querySelectorAll('[placeholder]').forEach(e=>/[가-힣]/.test(e.placeholder)&&o.add('ph '+e.id+' | '+e.placeholder));return[...o]}'''
STEPS=["go('home')","go('thList')","go('therapy')","go('spa')","openStores('hotel')","go('menu')","window.renderMenu&&renderMenu()","go('time')","go('loc')","go('confirm')","window.fillConfirm&&fillConfirm()","openProfile('p1')","openProfile('p2')","go('myDash');loadMyDash()","go('myBookings');loadMyBookings()","cancelBooking('b0')","cancelBooking('b4')","openReview('b4','p1')","openPayment('b4',450000)","document.querySelector('#payOv [data-m=bank_transfer]').click()","document.querySelector('#payOv [data-m=card]').click()","document.querySelector('#payOv [data-m=card_onsite]').click()","document.querySelector('#payOv [data-m=toss]')?.click()","go('favorites');renderFavorites()","go('coupons');renderCoupons()","go('notifications');renderNotifications()","go('terms');loadAgreements()","go('safety');loadSafety()","go('account');loadAccount()","go('profileInfo')","openCountryPicker()","openLangPicker()","openMenu()","openInvite()","openServiceTypeSheet('thList')","openServiceTypeSheet('therapy')","openFilterSheet('thList')","openApSvcSheet()","openLocations()","openPlaceSheet()","go('applyForm');loadApplyStatus()","openChat('p1','Linh')","openIncoming()","switchBkTab('pay')","editMyProfile('p1')","editMyHours&&editMyHours('p1')","editAutoDuty&&editAutoDuty('p1')"]
with sync_playwright() as pw:
    b=pw.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox']); total={}
    for lang in ('vi','en','zh','ja','ko'):
      for prov in (False,True):
        pg=b.new_page(viewport={'width':390,'height':844}); errs=[]; dl=[]
        pg.on('pageerror',lambda e:errs.append(str(e)[:160])); pg.on('dialog',lambda d:(dl.append(d.message),d.dismiss()))
        pg.add_init_script(f"window.__svc={json.dumps(svc)};window.__srv={json.dumps(srv)};window.__prov={json.dumps(prov)};localStorage.setItem('massa_lang','{lang}');localStorage.setItem('massa.provTour','1');localStorage.setItem('massa_lang_user','1')")
        def route(r):
            u=r.request.url
            if u=='http://t.test/': return r.fulfill(body=html,content_type='text/html')
            if 'supabase-js' in u: return r.fulfill(body=fake,content_type='application/javascript',headers={'Access-Control-Allow-Origin':'*'})
            return r.abort()
        pg.route('**/*',route); pg.goto('http://t.test/'); pg.wait_for_timeout(1800)
        assert pg.evaluate("LANG_CUR")==lang; bad={}
        for s in STEPS:
            try: pg.evaluate("()=>{try{"+s+"}catch(e){return String(e)}}") 
            except Exception as e: errs.append(s+str(e)[:80])
            pg.wait_for_timeout(260)
            if lang!='ko':
                for x in pg.evaluate(LEFT): bad.setdefault(x,s)
            if lang=='en' and s in ("go('myBookings');loadMyBookings()","openPayment('b4',450000)","openCountryPicker()","cancelBooking('b0')","openIncoming()") : pg.screenshot(path='i_%d_%s.png'%(prov,STEPS.index(s)))
        if lang!='ko' and not prov:
            extra=svc+srv+[f'임박 취소·노쇼 3회 — 5회가 되면 7일간 예약이 제한됩니다.','실패: 권한이 없습니다.','예약이 취소되었습니다.\n\n🚫 임박 취소·노쇼 5회 — 7일간 새 예약이 제한됩니다.','Linh을(를) 차단할까요?\n차단하면 목록과 검색에서 숨겨집니다.','신고 사유를 입력하세요 (Linh)','국적 입력','기본가 300,000₫ 보다 낮게는 정할 수 없습니다.','저장 실패: 사진은 5장까지 올릴 수 있습니다.','🇺🇸 미국','아로마, 타이 ▾','결제 수단을 저장했습니다. 결제가 확인되면 결제완료로 바뀝니다.\n쿠폰 할인 5,000₫이 적용되었습니다.','로그인에 실패했습니다: x']
            dl.clear()
            for x in extra: pg.evaluate("x=>alert(x)",x)
            out=list(zip(extra,dl)); assert len(dl)==len(extra)
            for k,v in out:
                if any('가'<=c<='힣' for c in v): bad['T: '+k]=v
            if lang in('en','vi'): print(lang,[v for k,v in out if k in extra[-12:] or k.startswith(('아로마테라피 6','풀','핫 스톤마사지 9'))])
        if lang=='ko' and not prov:
            pg.evaluate("go('account');loadAccount()"); pg.wait_for_timeout(300); r=[]
            for l in ('en','ja','ko'): pg.evaluate(f"applyLang('{l}')"); pg.wait_for_timeout(200); r.append(pg.inner_text('#mpCountryVal')+' / '+pg.evaluate("document.getElementById('acvNation').textContent"))
            print('언어 바꾸기',r)
        print('==',lang,'마사지사' if prov else '손님','남은 한글',len(bad),'오류',errs[:5]); 
        for x,s in bad.items(): print('  ',s[:34],'→',x)
        pg.close()
    b.close()
