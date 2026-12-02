# massaviet.com 정적 사이트 생성기 — 페이지를 블록 데이터로 기술하고 HTML 을 찍어낸다.
# 10페이지 x 3언어 = 30개를 손으로 관리할 수 없어서 만들었다. 실행: python3 site-src/build.py
import os, re, shutil, html as H
from social import SOCIAL
import massage_content as mc
import city_content as cc
import guide_content as gc

SITE = "https://massaviet.com"
OUT  = "site"
SRC  = "site-src"
LANGS = ["ko", "en", "vi"]          # ko 는 루트, 나머지는 /en/ /vi/
APPLE = "https://apps.apple.com/kr/app/id6804698319"
SUPPORT = "support@massaviet.com"
# 스토어에 실제로 공개된 뒤에 True 로 바꾼다. 로그인한 브라우저에서 열린다고 공개된 게 아니다 —
# 로그아웃 상태로 PLAY 주소를 열어 200 이 나오는지 확인하고 바꿀 것.
# True 로 바꾸면: 설치 버튼이 살아나고, play_pending 안내 섹션이 사라진다.
# 같이 할 일: content_*.py 의 jsonld sameAs 에 PLAY 주소 추가.
# 2026-09-30 공개 확인하고 켰다. 로그아웃 상태 베트남에서 200, 앱 이름 노출까지 확인함.
PLAY_LIVE = True
PLAY = "https://play.google.com/store/apps/details?id=app.massa.hanoi"
# 사이트의 '로그인' 은 앱으로 보낸다. 로그인 코드를 사이트에 다시 만들면 두 군데가 되고,
# 이번 같은 로그인 버그가 생기면 두 번 고쳐야 한다. ?login=1 은 앱이 로그인 창을 여는 신호다.
APP_LOGIN = "https://app.massaviet.com/?login=1"
# 익명 조회 키 — 앱(index.html)에 이미 공개돼 있는 값이다. 두 벌로 두면 한쪽만 바뀐다.
# 빌드할 때 거기서 읽어 쓴다. 못 찾으면 남은 자리 띠만 안 뜨고 사이트는 그대로 나온다.
_m = re.search(r"eyJhbGciOiAiSFMyNTYi[A-Za-z0-9._-]*", open("index.html", encoding="utf-8").read())
ANON = _m.group(0) if _m else ""
# 폰트는 <link> 로 받는다 (style.css 의 @import 를 걷어냈다 — 직렬 로딩으로 1.4초를 잡아먹었다).
# 굵기도 줄였다. 쓰지 않는 300 과 이탤릭을 빼서 받아야 할 폰트 파일 수를 줄인다.
FONTS = ("https://fonts.googleapis.com/css2"
         # Cormorant 의 이탤릭은 남긴다. em 이 제목(세리프)에서도 쓰여서 빼면 글자가 눌린 듯 보인다.
         "?family=Cormorant+Garamond:ital,wght@0,400;0,600;1,400"
         "&family=Noto+Serif+KR:wght@400;500"
         "&family=Inter:wght@400;500;600&display=swap")

# 페이지 순서 = 네비게이션 순서. (파일명, 네비 노출 여부)
PAGES = [
    ("index",    True),  ("services", True),  ("guide",   True),
    ("safety",   True),  ("partner",  True),  ("faq",     True),
    ("about",    False), ("download", True),  ("contact", False),
    ("terms",    False), ("privacy",  False),
]

def url(lang, name):
    """언어·페이지에 해당하는 절대 경로를 만든다. ko 는 루트."""
    base = "" if lang == "ko" else f"/{lang}"
    return f"{base}/" if name == "index" else f"{base}/{name}.html"

def esc(s): return H.escape(str(s), quote=False)

# ── 블록 렌더러 ────────────────────────────────────────────
def r_hero(b, L, lang):
    cap = f'<div class="hero-cap">{esc(b["cap"])}</div>' if b.get("cap") else ""
    btns = "".join(
        f'<a class="btn{"" if i==0 else " ghost"}" href="{b["btns"][i][1]}">{esc(b["btns"][i][0])}</a>'
        for i in range(len(b.get("btns", []))))
    return f'''<div class="hero">
  <div class="wrap">
    <div class="rv">
      <span class="kicker">{esc(b.get("kicker",""))}</span>
      <h1>{b["h1"]}</h1>
      <p class="lead">{esc(b["lead"])}</p>
      <div class="btns">{btns}</div>
    </div>
    <div class="hero-img rv">
      <picture>
        <source media="(max-width:640px)" srcset="/img/hero-mobile.webp">
        <img src="/img/hero.webp" width="1082" height="992" alt="{esc(b.get("alt",""))}" fetchpriority="high">
      </picture>
      {cap}
    </div>
  </div>
</div>'''

def r_section(b, L, lang):
    soft = " soft" if b.get("soft") else ""
    head = ""
    if b.get("h2"):
        head = f'''<div class="sec-head rv">
      {f'<span class="kicker">{esc(b["kicker"])}</span>' if b.get("kicker") else ""}
      <h2>{b["h2"]}</h2>
      {f'<p class="lead">{esc(b["lead"])}</p>' if b.get("lead") else ""}
    </div>'''
    body = "".join(f'<p class="rv">{p}</p>' for p in b.get("body", []))
    inner = "".join(render(x, L, lang) for x in b.get("blocks", []))
    return f'<section class="{soft.strip()}"><div class="wrap">{head}{body}{inner}</div></section>'

def r_grid(b, L, lang):
    cs = "".join(f'''<div class="card rv"><span class="num">{esc(c.get("n",""))}</span>
      <h3>{esc(c["t"])}</h3><p>{esc(c["d"])}</p></div>''' for c in b["items"])
    return f'<div class="grid">{cs}</div>'

def r_pcards(b, L, lang):
    cs = ""
    for c in b["items"]:
        href = c.get("href", "")
        tag = "a" if href else "div"
        at = f' href="{href}"' if href else ""
        cs += f'''<{tag} class="pcard rv"{at}><div class="ph">
      <img src="/img/{c["img"]}.webp" loading="lazy" alt="{esc(c.get("alt", c["t"]))}"></div>
      <h3>{esc(c["t"])}</h3><p>{esc(c["d"])}</p></{tag}>'''
    return f'<div class="grid">{cs}</div>'

def r_steps(b, L, lang):
    ls = "".join(f'<li class="rv"><b>{esc(s["t"])}</b><span>{esc(s["d"])}</span></li>' for s in b["items"])
    return f'<ol class="steps">{ls}</ol>'

def r_table(b, L, lang):
    rs = "".join(f'<tr><th>{esc(k)}</th><td>{v}</td></tr>' for k, v in b["rows"])
    return f'<table class="tbl rv">{rs}</table>'

def r_faq(b, L, lang):
    ds = "".join(f'<details class="rv"><summary>{esc(q)}</summary><p>{esc(a)}</p></details>'
                 for q, a in b["items"])
    return f'<div class="faq">{ds}</div>'

def r_pull(b, L, lang):
    return f'<p class="pull rv">{b["text"]}</p>'

def r_note(b, L, lang):
    return f'<p class="note rv">{esc(b["text"])}</p>'

def r_cta(b, L, lang):
    """버튼 줄. 히어로의 .btns/.btn 을 그대로 쓴다 — 새 스타일을 만들지 않는다."""
    bs = "".join(f'<a class="btn{"" if i == 0 else " ghost"}" href="{h}">{esc(t)}</a>'
                 for i, (t, h) in enumerate(b["btns"]))
    sub = f'<p class="ctasub rv">{esc(b["sub"])}</p>' if b.get("sub") else ""
    return f'<div class="btns rv" style="justify-content:center">{bs}</div>{sub}'

def r_stores(b, L, lang):
    ios = f'''<a class="store" href="{APPLE}" rel="noopener">
      <svg width="22" height="26" viewBox="0 0 22 26" fill="currentColor" aria-hidden="true"><path d="M18.1 13.8c0-3 2.4-4.4 2.5-4.5-1.4-2-3.5-2.3-4.2-2.3-1.8-.2-3.5 1-4.4 1-.9 0-2.3-1-3.8-1-2 0-3.8 1.1-4.8 2.9-2 3.5-.5 8.8 1.5 11.7 1 1.4 2.1 3 3.6 2.9 1.4-.1 2-.9 3.7-.9 1.7 0 2.2.9 3.7.9 1.5 0 2.5-1.4 3.4-2.9 1.1-1.6 1.5-3.2 1.5-3.3-.1 0-2.9-1.1-2.9-4.4zM15.3 4.9c.8-1 1.3-2.3 1.2-3.7-1.2 0-2.6.8-3.4 1.8-.7.9-1.4 2.2-1.2 3.6 1.3.1 2.6-.7 3.4-1.7z"/></svg>
      <span><b>App Store</b><small>{esc(b["ios"])}</small></span></a>'''
    if PLAY_LIVE:
        and_ = f'''<a class="store" href="{PLAY}" rel="noopener">
      <svg width="22" height="26" viewBox="0 0 22 26" fill="currentColor" aria-hidden="true"><path d="M2 2.3v21.4c0 .5.3.9.7 1.1l11.5-11.8L2.7 1.2c-.4.2-.7.6-.7 1.1zm14.6 8.4L4.4 1.4l.2-.1 12.9 7.4-.9 2zM19.9 12c.5.3.8.8.8 1.3s-.3 1-.8 1.3l-2.6 1.5-1.6-2.8 1.6-2.8 2.6 1.5zM4.6 24.7l12-9.3.9 2-12.9 7.4-.2-.1z"/></svg>
      <span><b>Google Play</b><small>{esc(b["and"])}</small></span></a>'''
    else:
        and_ = f'''<span class="store off">
      <svg width="22" height="26" viewBox="0 0 22 26" fill="currentColor" aria-hidden="true"><path d="M2 2.3v21.4c0 .5.3.9.7 1.1l11.5-11.8L2.7 1.2c-.4.2-.7.6-.7 1.1zm14.6 8.4L4.4 1.4l.2-.1 12.9 7.4-.9 2zM19.9 12c.5.3.8.8.8 1.3s-.3 1-.8 1.3l-2.6 1.5-1.6-2.8 1.6-2.8 2.6 1.5zM4.6 24.7l12-9.3.9 2-12.9 7.4-.2-.1z"/></svg>
      <span><b>Google Play</b><small>{esc(b["soon"])}</small></span></span>'''
    return f'<div class="stores rv">{ios}{and_}</div>'

def r_ul(b, L, lang):
    """글머리 목록. 항목은 글자만 받는다(링크는 links 블록)."""
    return '<ul class="rv">' + "".join(f"<li>{esc(x)}</li>" for x in b["items"]) + "</ul>"

def r_links(b, L, lang):
    """다른 페이지로 가는 링크 목록 (마사지 종류 페이지끼리, 서비스 페이지 → 종류 페이지)."""
    return '<ul class="rv">' + "".join(f'<li><a href="{h}">{esc(t)}</a></li>' for t, h in b["items"]) + "</ul>"

def r_quote(b, L, lang):
    """상담·제휴 요청 폼. 보낸 값은 contact_request 테이블에 들어가고,
    DB 트리거가 관리자 메일을 띄운다 — 시크릿이 페이지에 내려오지 않게 하려는 구조다.
    제출 자바스크립트는 chrome() 의 공용 스크립트에 있다 (폼이 있는 페이지에서만 동작)."""
    f = b["fields"]
    def tx(key, req=False, area=False):
        star = '<span class="req">*</span>' if req else ""
        tag = (f'<textarea id="q_{key}" rows="5"></textarea>' if area
               else f'<input id="q_{key}" type="{f[key].get("type","text")}">')
        return (f'<label class="qf"><span>{esc(f[key]["label"])}{star}</span>{tag}</label>')
    return f'''<form class="quote rv" id="quoteForm" novalidate>
  <h2>{esc(b["h2"])}</h2>
  <p class="qlead">{esc(b["lead"])}</p>
  {tx("company", True)}
  <div class="qrow">{tx("person", True)}{tx("phone", True)}</div>
  {tx("email", True)}
  {tx("region")}
  {tx("message", area=True)}
  <button type="submit" class="btn qsend">{esc(b["send"])}</button>
  <p class="qmsg" id="quoteMsg" data-ok="{esc(b["ok"])}" data-fail="{esc(b["fail"])}"
     data-need="{esc(b["need"])}" data-sending="{esc(b["sending"])}"></p>
  <p class="qnote">{esc(b["note"])}</p>
</form>'''

R = {"hero": r_hero, "section": r_section, "grid": r_grid, "pcards": r_pcards,
     "steps": r_steps, "table": r_table, "faq": r_faq, "pull": r_pull,
     "note": r_note, "stores": r_stores, "cta": r_cta, "ul": r_ul, "links": r_links,
     "quote": r_quote}

def render(b, L, lang): return R[b["type"]](b, L, lang)

def _blocks_flat(blocks):
    for b in blocks:
        yield b
        for x in b.get("blocks", []) or []:
            yield from _blocks_flat([x])

def auto_faq_ld(page):
    """faq 블록이 있으면 FAQPage 구조화 데이터를 자동으로 만든다. 언어마다 손으로 쓰지 않기 위함."""
    import json
    items = []
    for b in _blocks_flat(page["blocks"]):
        if b.get("type") == "faq":
            items += b["items"]
    if not items:
        return ""
    return json.dumps({
        "@context": "https://schema.org", "@type": "FAQPage",
        "mainEntity": [{"@type": "Question", "name": q,
                        "acceptedAnswer": {"@type": "Answer", "text": a}} for q, a in items]
    }, ensure_ascii=False, indent=1)

# ── 페이지 골격 ────────────────────────────────────────────
def css_version():
    """Caddy 가 style.css 를 10분 캐시한다. 내용 해시를 쿼리로 붙여 배포 즉시 반영되게 한다."""
    import hashlib
    return hashlib.md5(open(f"{SRC}/style.css", "rb").read()).hexdigest()[:8]

CSSV = ""

def chrome(lang, name, L, body, page):
    cur = ' aria-current="page"'
    nav = "".join(
        '<a href="%s"%s>%s</a>' % (url(lang, n), cur if n == name else "", esc(L["nav"][n]))
        for n, show in PAGES if show and n not in ("index", "download"))
    langsw = "".join(
        f'<a href="{url(l,name)}" hreflang="{l}" aria-current="{"true" if l==lang else "false"}">{L["langname"][l]}</a>'
        for l in LANGS)
    fcol = lambda title, items, extra="": (
        f'<div><h4>{esc(title)}</h4><ul>'
        + "".join(f'<li><a href="{url(lang,n)}">{esc(L["nav"][n])}</a></li>' for n in items)
        + extra + '</ul></div>')
    alts = "".join(
        f'<link rel="alternate" hreflang="{l}" href="{SITE}{url(l,name)}">' for l in LANGS
    ) + f'<link rel="alternate" hreflang="x-default" href="{SITE}{url("ko",name)}">'
    # 검색엔진 소유 확인 메타. 루트(massaviet.com = ko/index)만 보므로 거기에만 넣는다.
    verify = ('<meta name="msvalidate.01" content="0B78D4CC15B1549A5F90A122DD123EAC">'
              '<meta name="naver-site-verification" content="8b5230440cfac17b5ac2953976ea3b080f095706">'
              ) if (lang=="ko" and name=="index") else ""
    # 손님 대부분이 베트남 분들인데 루트(massaviet.com)는 한국어다. 처음 들어온 사람을
    # 자기 언어로 보내 준다. 한국어 기기는 그대로 두고, 영어 기기는 /en/, 나머지는 전부 /vi/.
    #
    # 조심한 것 세 가지.
    #  · ko 페이지에서만 판단한다. /vi/·/en/ 에서 또 튕기면 무한 왕복이 된다
    #  · 검색 로봇은 건드리지 않는다. 구글이 한국어 루트를 영어로 색인해 버리면 손해다
    #  · 한 번 정해지면 기억한다. 언어 전환을 누른 사람을 다시 튕기면 바꿀 수가 없다
    # <head> 안에서 먼저 돌려야 한국어 화면이 깜빡였다가 넘어가는 꼴을 안 본다.
    langredir = "" if lang != "ko" else (
        '<script>(function(){try{'
        'var K="massa_site_lang";'
        'if(/bot|crawl|spider|slurp|yeti|daum|facebookexternalhit|preview/i.test(navigator.userAgent))return;'
        'if(localStorage.getItem(K))return;'
        'var l=(navigator.language||"").slice(0,2).toLowerCase();'
        'var t=l==="ko"?null:(l==="en"?"en":"vi");'
        'if(!t){localStorage.setItem(K,"ko");return;}'
        'localStorage.setItem(K,t);'
        'location.replace(t==="en"?' + repr(url("en", name)) + ':' + repr(url("vi", name)) + ');'
        '}catch(e){}})();</script>'
    )
    ld = page.get("jsonld") or auto_faq_ld(page)
    ld = f'<script type="application/ld+json">{ld}</script>' if ld else ""
    # 소셜 채널 줄 (푸터). 평소엔 잉크색, 올리면 브랜드색으로 — 사이트 톤을 깨지 않으려고.
    social_row = "".join(
        f'<a href="{u}" style="--bc:{c}" aria-label="{esc(n)}" title="{esc(n)}"'
        f' target="_blank" rel="noopener noreferrer">'
        f'<svg viewBox="0 0 24 24" width="20" height="20" fill="currentColor" aria-hidden="true">'
        f'<path d="{d}"/></svg></a>'
        for _k, n, u, c, d in SOCIAL)
    # 테라피스트 모집 배너. 지금은 공급이 병목이라 전 페이지 맨 위에 크게 둔다.
    # 모집 페이지 자신에는 안 붙인다 — 이미 와 있는 사람에게 또 권할 이유가 없다.
    # 안쪽을 .wrap 으로 감싸야 본문과 같은 폭에서 가운데로 모인다.
    # 감싸지 않으면 넓은 화면에서 글이 왼쪽 끝에 붙어 눈에 안 들어온다.
    slot_pre = esc(L["slot_pre"]); slot_closed = esc(L["slot_closed"])
    rbar = "" if name == "partner" else (
        f'<a class="rbar" href="{url(lang,"partner")}"><span class="wrap">'
        f'<span class="rb-tag">{esc(L["rbar_tag"])}</span>'
        f'<span class="rb-main"><b>{esc(L["rbar"])}</b>'
        f'<em>{esc(L["rbar_sub"])}</em></span>'
        f'<span class="rb-go">{esc(L["rbar_cta"])}</span></span></a>')

    # 모집 팝업. 띠만으로는 지나치는 사람이 많아서 한 번은 정면으로 보여 준다.
    # 닫으면 기억하고 한동안 다시 띄우지 않는다 — 고객용 사이트라 귀찮게 하면 안 된다.
    pop = "" if name == "partner" else f'''
<div class="jp" id="jp" hidden>
  <div class="jp-bd" data-jpclose></div>
  <div class="jp-card" role="dialog" aria-modal="true" aria-labelledby="jpH">
    <button class="jp-x" data-jpclose aria-label="close">&times;</button>
    <div class="jp-art"><span class="jp-orb"></span><span class="jp-orb"></span></div>
    <div class="jp-body">
      <span class="jp-tag">{esc(L["rbar_tag"])}</span>
      <h3 id="jpH">{esc(L["pop_h"])}</h3>
      <p class="jp-sub">{esc(L["pop_sub"])}</p>
      <ul class="jp-li">
        <li>{esc(L["pop_li1"])}</li>
        <li>{esc(L["pop_li2"])}</li>
        <li>{esc(L["pop_li3"])}</li>
      </ul>
      <a class="jp-go" href="{url(lang,'partner')}">{esc(L["pop_cta"])}</a>
      <button class="jp-later" data-jpclose>{esc(L["pop_later"])}</button>
    </div>
  </div>
</div>'''
    return f'''<!DOCTYPE html>
<!-- 자동 생성 파일이다. 고치려면 site-src/content_{lang}.py 를 고치고 build.py 를 다시 돌린다 -->
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<link rel="icon" href="/favicon.ico" sizes="any"><link rel="icon" type="image/png" sizes="192x192" href="/favicon-192.png"><link rel="apple-touch-icon" href="/apple-touch-icon.png">
<title>{esc(page["title"])}</title>
<meta name="description" content="{esc(page["desc"])}">
<link rel="canonical" href="{SITE}{url(lang,name)}">
{alts}
<meta property="og:type" content="website">
<meta property="og:site_name" content="massa">
<meta property="og:locale" content="{ {'ko':'ko_KR','en':'en_US','vi':'vi_VN'}[lang] }">
<meta property="og:title" content="{esc(page["title"])}">
<meta property="og:description" content="{esc(page["desc"])}">
<meta property="og:url" content="{SITE}{url(lang,name)}">
<meta property="og:image" content="{SITE}/img/hero.webp">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#1F4E5F">
{verify}
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="/style.css?v={CSSV}">
<link rel="stylesheet" href="{FONTS}" media="print" onload="this.media='all'">
<noscript><link rel="stylesheet" href="{FONTS}"></noscript>
{langredir}
{ld}
<meta name="google-adsense-account" content="ca-pub-9553196987277637">
<script async src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-9553196987277637" crossorigin="anonymous"></script>
</head>
<body>

<header class="site">
  <div class="wrap">
    <a class="brand" href="{url(lang,'index')}">m<span>ㅏ</span>ss<span>ㅏ</span></a>
    <nav class="main">{nav}
      <a href="/shop/">{esc(L["shop"])}</a>
      <span class="langs">{langsw}</span>
      <a class="navlogin" href="{APP_LOGIN}">{esc(L["login"])}</a>
      <a class="navcta" href="{url(lang,'download')}">{esc(L["cta"])}</a>
    </nav>
  </div>
</header>
{rbar}
<div class="slotbar" id="slotbar" hidden data-pre="{slot_pre}" data-closed="{slot_closed}"></div>
{body}

<footer class="site">
  <div class="wrap">
    <div class="cols">
      <div>
        <a class="brand" href="{url(lang,'index')}">m<span>ㅏ</span>ss<span>ㅏ</span></a>
        <p style="margin:0;max-width:30ch">{esc(L["footer_tag"])}</p>
      </div>
      {fcol(L["f_service"], ["services","guide","faq"], f'<li><a href="/shop/">{esc(L["shop"])}</a></li>')}
      {fcol(L["f_company"], ["about","safety","partner"])}
      {fcol(L["f_support"], ["download","contact","terms","privacy"])}
    </div>
    <div class="social">{social_row}</div>
    <div class="legal">{L["legal"]}</div>
  </div>
</footer>

{pop}

<!-- 운영 콘솔 진입. emoi 와 같은 자리(우하단 고정)에 둔다.
     링크만 공개돼 있고 실제 데이터는 /admin 의 로그인과 is_admin() 이 막는다. -->
<a class="opsbar" href="/admin/" rel="nofollow">
  <b>운영 콘솔</b><small>support@massaviet.com</small>
</a>

<div class="smartbar" id="smartbar">
  <button class="x" id="sbx" aria-label="close">×</button>
  <span>{esc(L["smart"])}</span>
  <a href="{url(lang,'download')}">{esc(L["smart_cta"])}</a>
</div>

<script>
// 스크롤 등장 — 움직임을 줄이도록 설정한 기기에서는 CSS 가 이미 무력화한다
(function(){{
  var io = new IntersectionObserver(function(es){{
    es.forEach(function(e){{ if(e.isIntersecting){{ e.target.classList.add('in'); io.unobserve(e.target); }} }});
  }}, {{rootMargin:'0px 0px -8% 0px'}});
  document.querySelectorAll('.rv').forEach(function(e){{ io.observe(e); }});
  // 언어를 직접 고른 사람은 그 선택을 기억한다.
  // 안 그러면 한국어를 보려고 KO 를 눌러도 <head> 의 자동 이동이 다시 베트남어로 튕겨낸다.
  document.querySelectorAll('.langs a[hreflang]').forEach(function(a){{
    a.addEventListener('click', function(){{
      try {{ localStorage.setItem('massa_site_lang', a.getAttribute('hreflang')); }} catch(e) {{}}
    }});
  }});
  // 창립 멤버 남은 자리 — 실제 승인 인원을 세어 보여준다.
  // ★ 숫자를 지어내지 않는다. 못 받으면 띠를 아예 안 띄운다. 거짓 긴박감은 쓰지 않는다.
  (function(){{
    var box = document.getElementById('slotbar'); if (!box) return;
    var CAP = 100;
    fetch('https://api.massaviet.com/rest/v1/providers?select=id&is_active=eq.true'
          + '&application_status=eq.approved', {{
      headers: {{ 'apikey': '{ANON}', 'Authorization': 'Bearer {ANON}', 'Prefer': 'count=exact', 'Range': '0-0' }}
    }}).then(function(r){{
      var cr = r.headers.get('content-range') || '';
      var total = parseInt((cr.split('/')[1] || ''), 10);
      if (!isFinite(total)) return;                       // 못 세면 조용히 안 띄운다
      var left = CAP - total;
      box.textContent = left > 0
        ? box.dataset.pre + ' ' + left + ' / ' + CAP
        : box.dataset.closed;
      box.hidden = false;
    }}).catch(function(){{}});
  }})();

  // 상담·제휴 폼. 값은 contact_request 로 들어가고 DB 트리거가 관리자 메일을 띄운다.
  // 메일 함수를 여기서 직접 부르지 않는 이유는 그 함수의 시크릿이 페이지에 내려오기 때문이다.
  (function(){{
    var form = document.getElementById('quoteForm'); if (!form) return;
    var msg = document.getElementById('quoteMsg');
    var btn = form.querySelector('.qsend');
    var v = function(k){{ return (document.getElementById('q_' + k).value || '').trim(); }};
    form.addEventListener('submit', function(ev){{
      ev.preventDefault();
      var row = {{ company: v('company'), person: v('person'), phone: v('phone'),
                  email: v('email'), region: v('region'), message: v('message'),
                  lang: document.documentElement.lang || '' }};
      // 필수 네 칸. 브라우저 기본 검사는 언어가 섞여 나와서 쓰지 않는다.
      if (!row.company || !row.person || !row.phone || !row.email) {{
        msg.textContent = msg.dataset.need; msg.className = 'qmsg bad'; return;
      }}
      btn.disabled = true;
      msg.textContent = msg.dataset.sending; msg.className = 'qmsg';
      fetch('https://api.massaviet.com/rest/v1/contact_request', {{
        method: 'POST',
        headers: {{ 'apikey': '{ANON}', 'Authorization': 'Bearer {ANON}',
                   'Content-Type': 'application/json', 'Prefer': 'return=minimal' }},
        body: JSON.stringify(row)
      }}).then(function(r){{
        if (!r.ok) throw new Error(r.status);
        form.querySelectorAll('input,textarea').forEach(function(e){{ e.value = ''; }});
        msg.textContent = msg.dataset.ok; msg.className = 'qmsg ok';
      }}).catch(function(){{
        // 실패를 성공처럼 보여 주면 손님은 기다리다 떠난다. 다른 길을 알려 준다.
        msg.textContent = msg.dataset.fail; msg.className = 'qmsg bad';
      }}).then(function(){{ btn.disabled = false; }});
    }});
  }})();

  // 앱 설치 띠는 한 번 닫으면 다시 띄우지 않는다
  var bar = document.getElementById('smartbar');
  try {{ if (localStorage.getItem('massa_sb') === 'off') bar.style.display = 'none'; }} catch(e) {{}}
  document.getElementById('sbx').onclick = function(){{
    bar.style.display = 'none';
    try {{ localStorage.setItem('massa_sb','off'); }} catch(e) {{}}
  }};

  // 모집 팝업 — 들어올 때마다 2.2초 뒤 한 번.
  // sessionStorage 라서 탭을 닫으면 기억이 사라진다. 즉 '방문할 때마다' 다시 뜬다.
  // 다만 사이트 안에서 메뉴를 눌러 돌아다니는 동안에는 다시 뜨지 않는다 —
  // 페이지마다 띄우면 사이트를 쓸 수가 없다.
  var jp = document.getElementById('jp');
  if (jp) {{
    var K = 'massa_jp';
    // 예전에 localStorage 로 최대 1일을 기억하던 때의 값이 남아 있으면 지운다.
    // 안 지우면 그때 닫았던 사람은 하루 동안 팝업을 못 본다.
    try {{ localStorage.removeItem(K); }} catch(e) {{}}
    var skip = false;
    try {{ skip = sessionStorage.getItem(K) === 'off'; }} catch(e) {{}}
    var close = function(){{
      jp.classList.remove('on');
      setTimeout(function(){{ jp.hidden = true; }}, 260);
      try {{ sessionStorage.setItem(K, 'off'); }} catch(e) {{}}
      document.removeEventListener('keydown', onEsc);
    }};
    var onEsc = function(e){{ if (e.key === 'Escape') close(); }};
    if (!skip) setTimeout(function(){{
      jp.hidden = false;
      // requestAnimationFrame 은 배경 탭에서 멈춘다. 그러면 팝업이 '열리다 만' 상태로
      // 굳는다. 레이아웃을 강제로 한 번 계산시키는 쪽이 탭 상태와 무관하게 동작한다.
      void jp.offsetWidth;
      jp.classList.add('on');
      document.addEventListener('keydown', onEsc);
      jp.querySelectorAll('[data-jpclose]').forEach(function(b){{ b.onclick = close; }});
    }}, 2200);
  }}
}})();
</script>
<script src="/shaders-hero.js" data-target=".hero" data-a="#F4F8F8" data-b="#D7E2E3" data-c="#FBF2E4" data-trail="#B8863B" data-opacity="0.9" defer></script>
</body>
</html>'''

# ── 마사지 종류별 페이지 ───────────────────────────────────
def massage_types():
    """DB(services)에서 활성 마사지 코스를 읽어 종류 → 시간 목록을 만든다.
    못 읽으면 빌드를 멈춘다 — 그대로 배포하면 종류 페이지가 사이트에서 사라진다."""
    import json, urllib.request
    q = ("https://api.massaviet.com/rest/v1/services?select=massage_type,duration_min,created_at"
         "&category=eq.massage&is_active=eq.true")
    try:
        req = urllib.request.Request(q, headers={"apikey": ANON, "Authorization": f"Bearer {ANON}"})
        rows = json.load(urllib.request.urlopen(req, timeout=20))
    except Exception as e:
        raise SystemExit(f"services 조회 실패 — 빌드 중단: {e}")
    dur, last = {}, {}
    for r in rows:
        t = r.get("massage_type")
        if t not in mc.TYPES["ko"]:
            continue
        dur.setdefault(t, set()).add(int(r["duration_min"]))
        last[t] = max(last.get(t, mc.UPDATED), (r.get("created_at") or "")[:10])
    order = [t for t in mc.ORDER if t in dur]
    return order, {t: sorted(dur[t]) for t in order}, last

def massage_list_section(lang, types):
    """서비스 페이지 맨 아래에 붙는 종류별 페이지 링크."""
    M, T = mc.LABELS[lang], mc.TYPES[lang]
    return {"type": "section", "kicker": M["list_kicker"], "h2": M["list_h2"], "lead": M["list_lead"],
            "blocks": [{"type": "links", "items": [(T[t]["name"], url(lang, f"massage/{mc.slug(t)}")) for t in types]}]}

def massage_page(lang, t, types, durations):
    M, c = mc.LABELS[lang], mc.TYPES[lang][t]
    others = [(mc.TYPES[lang][o]["name"], url(lang, f"massage/{mc.slug(o)}")) for o in types if o != t]
    return {
        "title": M["title"].format(name=c["name"]), "desc": c["desc"],
        "blocks": [
            {"type": "section", "kicker": M["kicker"], "h2": esc(c["name"]), "lead": c["lead"],
             "body": [esc(c["how"]), esc(M["visit"])]},
            {"type": "section", "soft": True, "h2": esc(M["h_for"]), "blocks": [{"type": "ul", "items": c["suits"]}]},
            {"type": "section", "h2": esc(M["h_note"]),
             "blocks": [{"type": "ul", "items": c["notes"]}, {"type": "note", "text": M["disclaimer"]}]},
            {"type": "section", "soft": True, "h2": esc(M["h_dur"]),
             "blocks": [{"type": "table", "rows": [(M["min"].format(n=n), esc(c["name"])) for n in durations]},
                        {"type": "note", "text": M["dur_note"]},
                        {"type": "cta", "btns": [(M["cta_app"], url(lang, "download")), (M["cta_guide"], url(lang, "guide"))]}]},
            {"type": "section", "h2": esc(M["others"]), "blocks": [{"type": "links", "items": others}]},
        ]}

def active_cities():
    """DB(providers)에서 승인·활성 마사지사 수를 도시별로 세어, MIN_ACTIVE 이상인 도시만 돌려준다.
    못 읽으면 빌드를 멈춘다 — 그대로 배포하면 도시 페이지가 사이트에서 사라진다."""
    import json, urllib.request
    q = ("https://api.massaviet.com/rest/v1/providers?select=city_code"
         "&application_status=eq.approved&is_active=eq.true")
    try:
        req = urllib.request.Request(q, headers={"apikey": ANON, "Authorization": f"Bearer {ANON}"})
        rows = json.load(urllib.request.urlopen(req, timeout=20))
    except Exception as e:
        raise SystemExit(f"providers 조회 실패 — 빌드 중단: {e}")
    n = {}
    for r in rows:
        n[r.get("city_code")] = n.get(r.get("city_code"), 0) + 1
    return [c for c in cc.ORDER if n.get(c, 0) >= cc.MIN_ACTIVE]

def city_list_section(lang, cities):
    """서비스 페이지 맨 아래에 붙는 도시별 페이지 링크."""
    C = cc.LABELS[lang]
    return {"type": "section", "kicker": C["list_kicker"], "h2": C["list_h2"], "lead": C["list_lead"],
            "blocks": [{"type": "links", "items": [(cc.CITIES[lang][c]["name"], url(lang, f"city/{cc.SLUG[c]}")) for c in cities]}]}

def city_page(lang, c, cities, types):
    C, x = cc.LABELS[lang], cc.CITIES[lang][c]
    others = [(cc.CITIES[lang][o]["name"], url(lang, f"city/{cc.SLUG[o]}")) for o in cities if o != c]
    blocks = [
        {"type": "section", "kicker": C["kicker"], "h2": esc(C["title"].split(" | ")[0].format(name=x["name"])),
         "lead": C["lead"].format(name=x["name"]),
         "blocks": [{"type": "cta", "btns": [(C["cta_app"], url(lang, "download")), (C["cta_guide"], url(lang, "guide"))]}]},
        {"type": "section", "soft": True, "h2": esc(C["h_areas"]),
         "blocks": [{"type": "ul", "items": x["areas"]}, {"type": "note", "text": C["areas_note"]}]},
        {"type": "section", "h2": esc(C["h_services"]), "blocks": [{"type": "ul", "items": C["services"]}]},
        {"type": "section", "soft": True, "h2": esc(C["h_steps"]), "blocks": [{"type": "ul", "items": C["steps"]}]},
        {"type": "section", "h2": esc(C["h_hotel"]), "body": [esc(C["hotel"])],
         "blocks": [{"type": "note", "text": C["disclaimer"]}]},
        {"type": "section", "soft": True, "h2": esc(C["h_types"]),
         "blocks": [{"type": "links", "items": [(mc.TYPES[lang][t]["name"], url(lang, f"massage/{mc.slug(t)}")) for t in types]}]},
    ]
    if others:
        blocks.append({"type": "section", "h2": esc(C["h_cities"]), "blocks": [{"type": "links", "items": others}]})
    return {"title": C["title"].format(name=x["name"]), "desc": C["desc"].format(name=x["name"]), "blocks": blocks}

def guide_list_section(lang):
    """홈·서비스·이용 안내 페이지 아래에 붙는 이용 팁 글 링크."""
    G = gc.LABELS[lang]
    return {"type": "section", "soft": True, "kicker": G["list_kicker"], "h2": G["list_h2"], "lead": G["list_lead"],
            "blocks": [{"type": "links", "items": [(gc.ARTICLES[lang][a]["name"], url(lang, f"tips/{a}")) for a in gc.ORDER]}]}

def tip_page(lang, a):
    G, x = gc.LABELS[lang], gc.ARTICLES[lang][a]
    others = [(gc.ARTICLES[lang][o]["name"], url(lang, f"tips/{o}")) for o in gc.ORDER if o != a]
    blocks = [{"type": "section", "kicker": G["kicker"], "h2": esc(x["name"]), "lead": x["lead"]}]
    for i, sec in enumerate(x["secs"]):
        inner = [{"type": "ul", "items": sec["items"]}] if sec.get("items") else []
        blocks.append({"type": "section", "soft": i % 2 == 0, "h2": esc(sec["h2"]),
                       "body": [esc(t) for t in sec["body"]], "blocks": inner})
    blocks.append({"type": "section", "h2": esc(G["others"]),
                   "blocks": [{"type": "links", "items": others}, {"type": "note", "text": G["disclaimer"]},
                              {"type": "cta", "btns": [(G["cta_app"], url(lang, "download")), (G["cta_guide"], url(lang, "guide"))]}]})
    return {"title": G["title"].format(name=x["name"]), "desc": x["desc"], "blocks": blocks}

# ── 빌드 ───────────────────────────────────────────────────
def build():
    import importlib, sys
    global CSSV
    sys.path.insert(0, SRC)
    os.makedirs(OUT, exist_ok=True)
    shutil.copy(f"{SRC}/style.css", f"{OUT}/style.css")
    shutil.copy(f"{SRC}/shaders-hero.js", f"{OUT}/shaders-hero.js")   # 첫 화면 셰이더 배경 로더 (2026-10-22)
    CSSV = css_version()

    # 관리자 지표 화면은 콘텐츠 페이지가 아니라 앱이다. 템플릿을 타지 않고 그대로 옮긴다.
    # 접근 통제는 여기가 아니라 DB 함수(admin_dashboard)가 한다.
    shutil.copytree(f"{SRC}/admin", f"{OUT}/admin", dirs_exist_ok=True)
    shutil.copytree(f"{SRC}/shop", f"{OUT}/shop", dirs_exist_ok=True)   # 마사지 용품 쇼핑몰 (2026-11-19)

    MT, DUR, MT_LASTMOD = massage_types()
    CITY = active_cities()
    written = []
    for lang in LANGS:
        mod = importlib.import_module(f"content_{lang}")
        L, P = mod.LABELS, mod.PAGES
        d = OUT if lang == "ko" else f"{OUT}/{lang}"
        os.makedirs(d, exist_ok=True)
        for name, _ in PAGES:
            if name not in P:
                raise SystemExit(f"{lang}: '{name}' 페이지 콘텐츠가 없다")
            page = P[name]
            # play_pending 블록은 '안드로이드 아직 안 나왔다'는 안내다. 출시되면 사라져야 한다.
            blocks = [b for b in page["blocks"] if not (PLAY_LIVE and b.get("play_pending"))]
            if name == "services":
                blocks = blocks + [massage_list_section(lang, MT), city_list_section(lang, CITY)]
            if name in ("index", "services", "guide"):
                blocks = blocks + [guide_list_section(lang)]
            body = "".join(render(b, L, lang) for b in blocks)
            path = f"{d}/{'index' if name=='index' else name}.html"
            open(path, "w", encoding="utf-8", newline="\n").write(chrome(lang, name, L, body, page))
            written.append(path)
        # 마사지 종류별 페이지 — DB 에 활성 코스가 있는 종류만
        os.makedirs(f"{d}/massage", exist_ok=True)
        for t in MT:
            name = f"massage/{mc.slug(t)}"
            page = massage_page(lang, t, MT, DUR[t])
            body = "".join(render(b, L, lang) for b in page["blocks"])
            path = f"{d}/{name}.html"
            open(path, "w", encoding="utf-8", newline="\n").write(chrome(lang, name, L, body, page))
            written.append(path)
        # 도시별 페이지 — 승인·활성 마사지사가 MIN_ACTIVE 명 이상인 도시만
        os.makedirs(f"{d}/city", exist_ok=True)
        for c in CITY:
            name = f"city/{cc.SLUG[c]}"
            page = city_page(lang, c, CITY, MT)
            body = "".join(render(b, L, lang) for b in page["blocks"])
            path = f"{d}/{name}.html"
            open(path, "w", encoding="utf-8", newline="\n").write(chrome(lang, name, L, body, page))
            written.append(path)
        # 이용 팁 글 — 읽을거리 (2026-11-14, 애드센스 반려 대응)
        os.makedirs(f"{d}/tips", exist_ok=True)
        for a in gc.ORDER:
            name = f"tips/{a}"
            page = tip_page(lang, a)
            body = "".join(render(b, L, lang) for b in page["blocks"])
            path = f"{d}/{name}.html"
            open(path, "w", encoding="utf-8", newline="\n").write(chrome(lang, name, L, body, page))
            written.append(path)

    # sitemap — 세 언어 전부, 서로를 alternate 로 가리킨다
    us = ""
    for name, _ in PAGES:
        for lang in LANGS:
            alts = "".join(
                f'\n      <xhtml:link rel="alternate" hreflang="{l}" href="{SITE}{url(l,name)}"/>'
                for l in LANGS)
            pr = "1.0" if name == "index" else ("0.9" if name in ("services","guide","download") else "0.6")
            us += (f'  <url>\n    <loc>{SITE}{url(lang,name)}</loc>{alts}\n'
                   f'    <changefreq>monthly</changefreq>\n    <priority>{pr}</priority>\n  </url>\n')
    us += f'  <url>\n    <loc>{SITE}/shop/</loc>\n    <changefreq>weekly</changefreq>\n    <priority>0.8</priority>\n  </url>\n'
    for t in MT:
        name = f"massage/{mc.slug(t)}"
        for lang in LANGS:
            alts = "".join(
                f'\n      <xhtml:link rel="alternate" hreflang="{l}" href="{SITE}{url(l,name)}"/>'
                for l in LANGS)
            us += (f'  <url>\n    <loc>{SITE}{url(lang,name)}</loc>{alts}\n'
                   f'    <lastmod>{MT_LASTMOD[t]}</lastmod>\n'
                   f'    <changefreq>monthly</changefreq>\n    <priority>0.7</priority>\n  </url>\n')
    for c in CITY:
        name = f"city/{cc.SLUG[c]}"
        for lang in LANGS:
            alts = "".join(
                f'\n      <xhtml:link rel="alternate" hreflang="{l}" href="{SITE}{url(l,name)}"/>'
                for l in LANGS)
            us += (f'  <url>\n    <loc>{SITE}{url(lang,name)}</loc>{alts}\n'
                   f'    <lastmod>{cc.UPDATED}</lastmod>\n'
                   f'    <changefreq>weekly</changefreq>\n    <priority>0.8</priority>\n  </url>\n')
    for a in gc.ORDER:
        name = f"tips/{a}"
        for lang in LANGS:
            alts = "".join(
                f'\n      <xhtml:link rel="alternate" hreflang="{l}" href="{SITE}{url(l,name)}"/>'
                for l in LANGS)
            us += (f'  <url>\n    <loc>{SITE}{url(lang,name)}</loc>{alts}\n'
                   f'    <lastmod>{gc.UPDATED}</lastmod>\n'
                   f'    <changefreq>monthly</changefreq>\n    <priority>0.7</priority>\n  </url>\n')
    open(f"{OUT}/sitemap.xml", "w", encoding="utf-8", newline="\n").write(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"\n'
        '        xmlns:xhtml="http://www.w3.org/1999/xhtml">\n' + us + '</urlset>\n')

    # 애드센스 판매자 확인 (2026-10-22, 모아학원과 같은 계정)
    open(f"{OUT}/ads.txt", "w", encoding="utf-8", newline="\n").write(
        "google.com, pub-9553196987277637, DIRECT, f08c47fec0942fa0\n")
    # AdMob 앱 판매자 확인 (2026-11-15). massa 앱 광고는 emoi·KBizV 와 같은 AdMob 계정이다
    open(f"{OUT}/app-ads.txt", "w", encoding="utf-8", newline="\n").write(
        "google.com, pub-4286786332257064, DIRECT, f08c47fec0942fa0\n")

    open(f"{OUT}/robots.txt", "w", encoding="utf-8", newline="\n").write(
        "# massaviet.com — 소개 사이트는 전부 열고 사이트맵 위치를 알린다\n"
        "User-agent: *\nAllow: /\n"
        "# 관리자 화면은 색인할 이유가 없다 (보안 장치는 아니다 — 권한은 DB 가 본다)\n"
        "Disallow: /admin/\n\nSitemap: https://massaviet.com/sitemap.xml\n")

    # 네이버 소유확인 파일. 메타태그 방식과 둘 다 깔아 둔다 — 네이버가 어느 쪽을 보든 통과한다.
    # 내용은 파일 이름(확장자 제외)이어야 한다.
    nv = "naver107fcbfe0e4530f07911cbc3e3f54337"
    open(f"{OUT}/{nv}.html", "w", encoding="utf-8", newline="\n").write(nv)

    # IndexNow 키 파일. 배포가 docroot 를 통째로 갈아 끼우므로 빌드 산출물에 넣어야 남는다.
    # 키는 공개 값이다(검색엔진이 이 주소로 확인한다). 알림은 배포 스크립트가 site-src/indexnow.py 로 한다.
    ik = open(f"{SRC}/indexnow-key.txt", encoding="utf-8").read().strip()
    open(f"{OUT}/{ik}.txt", "w", encoding="utf-8", newline="\n").write(ik)

    print(f"HTML {len(written)}개 + admin + sitemap + robots + 네이버 확인파일 생성")
    return written

if __name__ == "__main__":
    build()
