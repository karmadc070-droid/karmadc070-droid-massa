# massa 작업 컨텍스트 노트

작업 중 내린 결정과 그 근거를 기록한다. 다음 세션은 이 문서와 checklist.md부터 읽는다.

## 2026-08-29 · API 도메인을 moahagwon.com 서브도메인으로

**결정**: 새 도메인을 사지 않고 기존 `moahagwon.com`의 서브도메인(`api.moahagwon.com`)을 massa API에 쓴다.

**근거**
- 현재 API 주소 `massa.141-164-46-88.sslip.io`는 무료 와일드카드 DNS라 **AAAA 레코드가 없다**. Apple 심사는 IPv6 환경에서 이뤄지며, 2차 리젝의 2.1(a)(로그인 무한 대기)의 원인 후보로 남아 있었다.
- `moahagwon.com`은 이미 Cloudflare DNS를 쓰고 있어 서브도메인 추가에 비용도 대기 시간도 없다.
- 브랜드가 다르지만 API 주소는 실사용자에게 노출되지 않는다.

**Cloudflare 프록시는 끈다(DNS only)**
- Supabase Realtime은 WebSocket, Storage는 대용량 업로드를 쓴다. Cloudflare 프록시는 이 둘에 제약(타임아웃·업로드 상한)이 있어 오작동 위험이 있다.
- 프록시를 끄면 A·AAAA를 직접 등록하게 되고, TLS는 Caddy가 Let's Encrypt로 자동 발급한다. IPv6 목적은 그대로 달성된다.

## 2026-08-29 · 관리자·파트너 기능을 웹으로 분리

**결정**: 앱은 고객 전용으로 두고, 관리자 13개 + 파트너 10개 화면을 `admin.moahagwon.com`으로 옮긴다.

**근거**
- 앱에 운영 기능이 섞여 있으면 심사관이 볼 수 없는 화면이 생겨 Guideline 2.3.1(숨겨진 기능) 소지가 있다. 지금은 demo 계정에 파트너 권한을 줘서 피하고 있는데, 이 방식은 데모 계정이 노출되면 일반 사용자도 운영 화면에 접근하게 된다(실제로 1.0에서 로그인 창에 데모 계정이 노출돼 있었다).
- 앱 용량·복잡도가 줄고 고객 플로우 검증이 쉬워진다.
- 운영자는 PC에서 쓰는 편이 실제로 편하다.

**한 번에 옮기지 않는 이유**
- index.html 3,950줄에서 23개 화면을 들어내는 작업이라 한 번에 하면 회귀를 잡기 어렵다. 관리자 → 파트너 순서로 나누고 각 단계마다 문법 검사와 고객 플로우 확인을 넣는다.

## 2026-08-29 · 채팅을 예약 이후로 제한

**결정**: 제공자 프로필에서 바로 채팅하지 못하게 하고, 예약이 있는 상대와만 채팅한다.

**근거**: 예약 전에 채팅이 열리면 앱을 거치지 않는 직거래로 이어진다. 제공자 연락처를 관리자 전용으로 돌린 것과 같은 목적이다.

**구현**: 버튼을 숨기는 대신 `openChat` 진입부에서 bookings를 조회해 막는다(취소 건 제외). 진입 지점이 프로필·예약완료·예약내역 세 곳이라 한 곳에서 검사해야 우회가 없다. 예약 완료 화면과 예약 내역 카드에 채팅 버튼을 새로 넣었다.

## 2026-08-29 · A 단계 실행 결과

- `api.moahagwon.com` A(141.164.46.88) + AAAA(2401:c080:1c02:7e6:5400:6ff:fe98:627f), 둘 다 DNS only
- Caddy `/root/Caddyfile`에 블록 추가 후 `docker exec caddy caddy reload` — 무중단. 기존 sslip.io 블록은 그대로 두어 구버전 앱 호환
- 검증: IPv4/IPv6 모두 401(정상), 로그인 255ms(기존 737ms)
- DB URL 치환 50건. **어느 컬럼인지 모른 채 UPDATE를 쓰지 않고** information_schema로 text·ARRAY 컬럼을 훑었더니 `providers.photo_urls`(배열) 25건이 추가로 나왔다. 추측했으면 절반을 놓쳤을 것

## 2026-08-29 · B0 단계에서 겪은 함정 세 가지

1. **스크립트 스코프**: `guardConsole`을 1136줄의 일반 `<script>`에 넣었더니 `refreshSession is not defined`. 앱 로직은 전부 1357줄의 `<script type="module">` 안에 있다. 모듈은 별도 스코프이므로 **관련 코드는 반드시 모듈 안에** 넣어야 한다.
2. **raw.githubusercontent.com 캐시**: 푸시 직후 배포해도 최대 5분간 옛 파일이 내려온다. 배포 스크립트는 `codeload.github.com/.../tar.gz/refs/heads/main`으로 받는다(항상 최신).
3. **try 블록 안의 가드**: `load()` 내부 try에 권한 검사를 넣었더니 실행되지 않았다. 앞선 await에서 흐름이 갈리면 건너뛴다. `(async () => { if (await guardConsole()) load(); })()` 처럼 **호출 자체를 감싸는** 편이 확실하다.

또한 noVNC 콘솔은 Shift가 안 먹으므로 `&&`를 쓸 수 없다(`77`로 깨진다). 명령은 한 줄씩 따로 입력한다.

## 2026-08-29 · 비밀번호 재설정에 massa.moahagwon.com 을 새로 만든 이유

**결정**: 재설정 페이지를 `admin.moahagwon.com`에 얹지 않고 `massa.moahagwon.com`을 새로 만들었다.

**근거**
- 재설정 메일은 고객에게도 간다. 링크가 `admin.`으로 시작하면 피싱처럼 보인다.
- Vercel 임시 도메인(`massa-seven.vercel.app`)은 git 미연동이라 갱신이 안 되고 있었다. 같은 VPS에서 고객용 웹앱까지 서빙하면 C2 항목도 함께 해결된다.
- A 레코드 하나 + Caddy 블록 하나로 끝나 비용도 복잡도도 늘지 않는다.

**GoTrue 쪽 필수 설정**: `GOTRUE_SITE_URL`과 `GOTRUE_URI_ALLOW_LIST`에 이 주소가 없으면 `resetPasswordForEmail`의 `redirectTo`가 무시되고 SITE_URL로 돌아간다. 지금 SITE_URL은 옛 Vercel 주소라 반드시 함께 바꿔야 한다.

## 2026-08-29 · Resend DNS는 수동 입력하지 말 것

Resend 도메인 화면의 DKIM 값은 UI에서 `p=MIGfMA0GCSqG[…]SIb3...` 처럼 중간 생략 표시가 붙어 나온다. 실제로 생략된 문자가 없는데도 `[…]`가 보이므로, 눈으로 읽어 옮기면 틀릴 위험이 있다. Cloudflare를 쓰면 **Auto configure** 버튼이 DKIM·MX·SPF 3개를 직접 넣어주므로 그쪽을 쓴다. 버튼을 눌러도 화면이 바로 안 바뀌고 "Temporarily unavailable"이 뜰 수 있는데, Cloudflare DNS 목록을 열어보면 이미 들어가 있다.

## 2026-08-29 · VPS 접속은 noVNC 말고 SSH를 쓸 것

**결정**: 앞으로 VPS 작업은 Vultr noVNC 대신 SSH로 한다.

```
& "C:\Program Files\Git\usr\bin\ssh.exe" -i "$env:USERPROFILE/.ssh/erp_vultr" -o BatchMode=yes root@141.164.46.88 '명령'
```

**근거 — noVNC에서 실제로 겪은 사고**
- Shift 조합이 깨진다(`+`→`=`, `_`→`-`). `dig +short`가 `dig =short`가 되고 `resend._domainkey`가 `resend.-domainkey`가 됐다.
- 사이드바의 **Ctrl 토글은 눌린 채로 유지된다**. 이걸 모르고 이어서 타이핑했더니 `clear`가 Ctrl+C/L/E/A/R로 들어가 로그인 세션이 끊겼고, Ctrl+S가 걸려 화면 출력이 멈췄다(Ctrl+Q로 복구).
- 그 뒤 키 입력 채널 자체가 죽어 사용자가 직접 타이핑해도 반응하지 않았다. 탭을 새로 열어도 마찬가지였다.

**Windows의 `C:\WINDOWS\System32\OpenSSH\ssh.exe`는 이 PC에서 아무 출력 없이 exit 255로 끝난다.** `ssh -V`조차 안 된다. Git 번들 ssh(`C:\Program Files\Git\usr\bin\ssh.exe`)는 정상 동작한다. 키는 `~/.ssh/erp_vultr`.

## 2026-08-29 · GoTrue 설정은 .env 변수명을 compose에서 확인하고 쓸 것

`docker-compose.yml`이 `GOTRUE_SITE_URL: ${SITE_URL}` 처럼 **다른 이름으로 매핑**한다. `.env`에 `GOTRUE_SITE_URL=`을 써도 읽히지 않는다. 실제로 이 실수로 1차 적용 때 SMTP만 바뀌고 SITE_URL은 옛 Vercel 주소 그대로였다.

| .env 에 쓸 이름 | 컨테이너 안 이름 |
| --- | --- |
| `SITE_URL` | `GOTRUE_SITE_URL` |
| `ADDITIONAL_REDIRECT_URLS` | `GOTRUE_URI_ALLOW_LIST` |
| `ENABLE_EMAIL_AUTOCONFIRM` | `GOTRUE_MAILER_AUTOCONFIRM` |
| `SMTP_*` | `GOTRUE_SMTP_*` |

검증은 `.env`가 아니라 `docker exec massa-auth env | grep GOTRUE_` 로 해야 한다.

## 2026-08-29 · 다국어를 CSS 클래스 순회에서 텍스트 노드 순회로 바꾼 이유

**문제**: 옛 `applyLang` 은 `I18N_SEL` 에 적힌 클래스만 훑고, 그마저도 `if (el.querySelector('*')) return;` 로 **자식 태그가 있으면 통째로 건너뛰었다**. 게다가 호출 지점이 4곳뿐이라 innerHTML 로 나중에 그려지는 목록·오버레이는 아예 번역 대상이 아니었다. "되는 것과 안 되는 것이 섞여 있다"는 증상의 원인이 이것이다.

**해결**: `translateTree()` 가 텍스트 노드를 전부 훑고, 각 노드에 한국어 원문을 `n.__ko` 로 보관한다. 여기에 `MutationObserver`(60ms 디바운스)를 붙여 새로 그려진 DOM 도 따라간다. 클래스에 의존하지 않으므로 오버레이든 동적 목록이든 상관없다.

**주의 두 가지**
1. 배너 제목·탭바·언어 버튼처럼 **전용 사전으로 따로 채우는 요소는 반드시 제외**해야 한다. 안 그러면 `__ko` 에 저장된 옛 값으로 서로 덮어쓴다. 단 `.banner` 통째로 빼면 그 안의 pill 까지 번역이 안 되므로 `.banner .bt, .banner .bd` 처럼 좁혀야 한다.
2. `alert`/`confirm`/`prompt` 는 DOM 이 아니므로 옵저버가 못 잡는다. 함수 자체를 래핑해 `T()` 를 태웠다 — 호출부 61곳을 고치지 않아도 된다.

## 2026-08-29 · 조합형 문구는 T() 말고 span 으로 쪼갤 것

`'아로마·스웨디시 · 한국어 가능 · 미딩 권역'` 같은 문장은 통째로 사전에 넣을 수 없다. 처음엔 생성 시점에 `T()` 로 감쌌는데, **카드를 만든 시점의 언어로 굳어** 언어를 바꿔도 그대로였다(목록을 다시 그리지 않으므로).

각 조각을 `<span>` 으로 감싸면 텍스트 노드가 나뉘어 사전에 개별로 걸리고, `translateTree` 가 그 자리에서 바꿔 준다. 다시 그릴 필요가 없다.

```js
// 나쁨 — 만든 시점 언어로 고정된다
const spec = list.map(s => T(TYPE_KO[s])).join('·');
// 좋음 — 언어를 바꾸면 그 자리에서 함께 바뀐다
const spec = list.map(s => '<span>' + TYPE_KO[s] + '</span>').join('·');
```

`T()` 는 DOM 밖(alert 문구, prompt 질문)에만 쓴다.

## 2026-08-29 · 사전 점검은 항목 단위 정규식으로

DICT 는 한 줄에 여러 항목이 들어 있는 줄이 있다. 줄 단위 정규식(`^\s*'key':\s*\[(.*)\]$`)으로 검사하면 **첫 항목만 보고 나머지를 놓쳐서** "zh/ja 누락 0개"라는 잘못된 결과가 나온다. 실제로는 56개가 비어 있었다. 항목 단위 패턴으로 세야 한다.

```python
re.compile(r"'((?:[^'\\]|\\.)*)'\s*:\s*\[((?:\s*'(?:[^'\\]|\\.)*'\s*,?)*)\]")
```

번역을 추가할 때는 `scripts/i18n-add.py` 를 고쳐 다시 실행한다. 같은 키는 덮어쓰므로 몇 번을 돌려도 결과가 같다.

## 2026-08-29 · 번역한 텍스트에서 숫자를 긁어내지 말 것

날짜 칩 마크업이 `<div class="day"><span class="dow">수</span>10</div>` 인데, 날짜를 이렇게 읽고 있었다.

```js
el.textContent.replace(/\D/g, '')   // '수10' → '10'
```

요일을 번역하자 베트남어 수요일이 `T4` 가 되면서 `T410` → **`410`** 이 됐다. 확인 화면에 `06/410` 이 찍혔고, 더 나쁜 건 `submitBooking()` 도 같은 코드를 써서 **잘못된 날짜로 예약이 저장될 수 있었다**.

교훈: 화면에 보이는 문자열은 번역되면 내용이 바뀐다. 거기서 값을 파싱하면 안 된다. `selectedDayNum()` 처럼 라벨 요소를 빼고 읽거나, 애초에 `data-*` 속성에 값을 따로 두는 편이 안전하다. 다국어를 붙일 때는 **문자열을 파싱하는 코드부터 찾아볼 것**.

## 알려진 함정 (반복 확인됨)

- **GitHub 푸시**: 저장소 소유자는 `karmadc070-droid`, PC 자격증명은 `parkdongchun-77`. 협업자로 초대·수락해 해결함. push가 멈추면 대기 중인 git 프로세스를 죽이고 재시도.
- **Codemagic 빌드 번호**: `app-store-connect get-latest-*`가 항상 0을 반환해 중복 실패. `$PROJECT_BUILD_NUMBER` 사용 중.
- **마케팅 버전**: 출시된 버전 트레인은 닫힌다. `capacitor/package.json`의 version을 올려야 한다.
- **ASC 웹 UI**: `/apps/<id>/distribution/...`로 직접 열면 렌더링 안 됨. `/apps`부터 SPA 내부 링크를 클릭할 것.
- **CSS 우선순위**: `#id { display: ... }`가 `.screen { display:none }`을 덮어써 비활성 화면이 남는 사고가 있었다(#chat). 화면 전용 스타일은 반드시 `#id.on`으로 쓸 것.

## 2026-08-30 · 결제창을 여는 페이지를 웹에 따로 둔다

**결정**: 토스 결제창을 앱에서 직접 띄우지 않고, `pay-start.html` 이라는 웹 페이지가 띄우게 한다.
앱은 그 주소를 앱 내 브라우저(SFSafariViewController)로 연다.

**근거**
- 토스 SDK 의 `requestPayment` 는 현재 페이지를 토스 도메인으로 **이동**시킨다.
  Capacitor 웹뷰는 `capacitor://localhost` 라, 여기서 이동하면 앱 껍데기 자체를 벗어난다.
- 사파리로 나가버리면 돌아올 방법이 없고 App Store 가이드라인 4 소지도 생긴다.
- 웹과 앱이 같은 페이지를 쓰므로 결제 코드 경로가 하나로 유지된다. 모아학원처럼 iOS 결제를 꺼둘 필요가 없다.

**대안으로 검토한 것**: 앱 안에 토스 SDK 를 넣고 결제창만 새 창으로 — 웹뷰에서 팝업 차단·복귀 문제가 그대로 남아 버렸다.

## 2026-08-30 · 앱 복귀는 파라미터가 아니라 호스트로 가른다

**발견한 버그**: `native.js` 가 `searchParams.get("code")` 로 결제 복귀를 판별하고 있었다.
그런데 **OAuth PKCE 로그인도 `code=` 를 달고 돌아온다**(`massa://auth?code=...`).
구글 로그인 키가 들어오는 순간 로그인이 결제 처리로 새게 되어 있었다.

**수정**: `massa://auth` / `massa://pay` 의 **호스트**로 가른다. 5개 URL 케이스로 검증했다.

**교훈**: 딥링크는 목적지를 경로에 박아야 한다. 쿼리 파라미터는 서로 다른 흐름이 우연히 같은 이름을 쓴다.

## 2026-08-30 · 토스 결제 수단은 켜기 전까지 숨긴다

`TOSS_ENABLED = false` 상수 하나로 결제 시트에서 감춘다. 키가 없으면 결제창이 뜨지 않는데,
눌러도 안 되는 버튼은 App Store 4.0 리젝 사유다. 소셜 로그인에서 이미 한 번 겪었다.
토스 키를 VPS 에 넣는 날 이 상수를 `true` 로 바꾼다.

**남겨둔 것**: 결제 시트의 기존 `카드`·`QR`·`은행 이체` 는 PG 연결 없이 `is_paid=true` 로 찍는
자리표시자다. 이번 작업 범위 밖이라 건드리지 않았다. 토스가 살아나면 이것들의 처리를 따로 정해야 한다.

## 2026-08-30 · 애플 소셜 로그인 — 비밀 파일은 scp 로 넘긴다

**결정**: `.p8` 을 noVNC 로 타이핑하지 않고, 사장님이 다운로드한 파일을 **그대로 scp** 로 VPS 에 올렸다.

**근거**
- `.p8` 은 여러 줄 PEM 이라 noVNC 클립보드로 넣기 어렵다. 예전에 noVNC 에서 Ctrl 키가 눌린 채 고정돼 세션이 날아간 적이 있다.
- scp 는 파일 내용을 열지 않고 전달만 한다. 서버 안에서 `vps-apple-secret.sh` 가 JWT 를 만들고 `.p8` 을 shred 한다.
- 결과 검증: JWT 3파트 289자, `/auth/v1/settings` 에서 `apple: true`.

**Windows 에서 SSH·SCP 는 Git 번들을 쓴다.** `C:\WINDOWS\System32\OpenSSH\ssh.exe` 는 출력 없이 255 로 죽는다.
`C:\Program Files\Git\usr\bin\{ssh,scp}.exe` 를 쓸 것.

**PowerShell 로 원격 셸 스크립트를 넘기지 말 것.** 한글·괄호·따옴표에서 BOM 과 CRLF 가 섞여 깨진다.
설정 파일은 로컬에 만들어 **scp 로 올리는 편이 확실하다** (`apple.conf` 를 printf 로 만들려다 빈 파일이 됐다).

**긴 스크립트는 nohup 으로 띄우고 로그를 본다.** `pip install cryptography` 때문에 SSH 응답이 먼저 끊겨
"실패한 줄 알았는데 실제로는 성공"한 상황이 나왔다. 두 번째 실행이 "apple.p8 없음"으로 죽어서야 알았다.

**만료일 2027-03-01.** 애플 클라이언트 시크릿은 최대 6개월이다. 만료 전 재발급이 필요하다.
`.p8` 은 서버에서 지웠으므로, 갱신하려면 사장님 다운로드 폴더의 원본이나 애플에서 새 Key 가 필요하다.

## 2026-09-04 · 소셜 로그인 3종 완료 — 가려진 시크릿을 걸러낸 방법

**결과**: `/auth/v1/settings` 에서 `google: true` / `kakao: true` / `apple: true`.
앱에서 버튼 3개(`Google로 계속하기`·`카카오로 계속하기`·`Apple로 계속하기`)가 그려지는 것까지 확인했다.

**걸러낸 사고**: 구글 콘솔은 클라이언트 시크릿을 `****lLXk` 처럼 뒤 4자리만 남기고 가린다.
사장님이 그 표시값을 복사해 넣었고, 그대로 적용했으면 **구글 버튼은 뜨는데 로그인만 실패**했을 것이다.
예전에 4.0 리젝을 받은 바로 그 상태다.

적용 전 검사로 잡았다 — **길이와 `*` 포함 여부**.
정상값은 `GOCSPX-` 로 시작하는 35자, 문제값은 8자에 `*` 포함이었다.
구글만 빼고 카카오를 먼저 적용한 뒤, 새 시크릿을 받아 구글을 켰다.

**교훈**: 콘솔 화면에서 복사한 시크릿은 믿지 말고 **형식을 먼저 검증한다.**
`vps-apply-social-keys.sh` 는 값이 있으면 무조건 `ENABLED=true` 로 켜므로, 스크립트가 걸러주지 않는다.

**키 파일 처리**: VPS 는 스크립트가 shred, 로컬 `social.keys` 는 0으로 덮어쓴 뒤 삭제했다.

## 2026-09-04 · 시크릿이 진짜 맞는지 실계정 없이 확인하는 법

**문제**: 소셜 로그인 설정이 맞는지 확인하려면 실계정으로 로그인해야 한다고 생각했다.
동의 화면까지는 확인되지만 **토큰 교환**은 못 본다. 여기가 깨져 있으면 심사자가 로그인 실패를 만나 2.1 리젝이다.

**방법**: 각 provider 의 토큰 엔드포인트에 **일부러 틀린 code** 로 요청한다.

- 시크릿이 틀리면 → `invalid_client` (클라이언트 인증 자체가 실패)
- 시크릿이 맞으면 → `invalid_grant` (클라이언트는 통과, code 만 틀림)

구글·카카오·애플 셋 다 `invalid_grant` 가 나왔다. 특히 **애플 JWT 와 .p8/Key ID 짝**이 이걸로 확인됐다 —
서버에서 만든 값이라 가장 불확실했던 부분이다. 스크립트는 `scripts/vps-verify-social-secrets.sh`.
시크릿은 VPS 안에서 읽고 출력하지 않는다.

**교훈**: "실계정이 없으면 검증 불가"라고 단정하기 전에, 실패 응답이 원인별로 갈리는지 본다.
OAuth 는 클라이언트 인증 실패와 코드 오류를 다른 코드로 돌려준다.

## 2026-09-04 · 비로그인 접근은 막는 게 아니라 열어두는 게 맞다

"로그인 없이 다 클릭된다"는 지적을 받고 확인했다. **바꾸지 않기로 했다.**

- 애플은 로그인 없이 볼 수 있는 콘텐츠를 로그인 뒤에 숨기면 **5.1.1(v)** 로 리젝한다.
  둘러보기는 열고 **행동할 때 로그인을 요구**하는 지금 구조가 애플이 권하는 방향이다.
- 행동 지점 28곳에 가드가 있고, 세션 없는 브라우저로 실제 호출해 전부 로그인창이 뜨는 것을 확인했다.
- **UI 가드는 우회 가능하므로 DB 를 직접 확인했다.** anon 키로 REST 를 찔러 읽기는 전부 빈 결과,
  쓰기는 6개 테이블 전부 42501(RLS 위반). 전 테이블 RLS 켜짐.

**테스트하다 헛짚은 것**: 함수명을 `toggleFav` 로 호출해 "가드 없음"으로 오판했다.
실제 이름은 `toggleFavorite` 이고 가드가 있다. **존재하지 않는 함수 호출은 조용히 통과한 것처럼 보인다.**
호출 전에 `typeof` 로 존재를 확인할 것.

## 2026-09-05 · 화면이 꽉 차지 않던 원인 — 목업 프레임이 남아 있었다

**증상**: 앱을 켜면 화면에 꽉 차지 않고 좌우로 움직인다.

**원인**: `.phone` 은 데스크톱에서 볼 때 쓰는 폰 목업 프레임이다(테두리 10px, 둥근 모서리 36px, 가짜 상태바).
이걸 벗기는 규칙이 `@media (max-width: 767px)` 안에만 있어서 **세로 아이폰만** 적용됐다.
가로 모드 아이폰(844x390)과 아이패드(820x1180)는 기준을 넘어 목업 카드가 화면 가운데 떠 있었다.
가로 모드에서는 카드 높이(560px)가 화면 높이(390px)보다 커서 잘리기까지 했다.

**결정**: 미디어쿼리를 건드리지 않고 `body.nativeapp` 클래스를 추가했다.
`IS_NATIVE_APP` 이 true 일 때만 붙으므로 **웹은 그대로**다. 목업은 데스크톱 미리보기용이니 웹에서는 남겨야 한다.
폭 기준으로 판단하면 또 다른 기기에서 새는 반면, "앱인가"로 판단하면 크기·방향과 무관하게 항상 맞다.

**교훈**: 반응형은 한 크기가 아니라 **경계값을 넘겨가며** 봐야 한다.
767/768 경계 하나 때문에 가로 모드와 아이패드가 통째로 빠졌는데, 세로 아이폰만 테스트해서 세 번의 출시 동안 못 봤다.

**부수 확인**: VPS 논리 백업은 이미 돌고 있었다(`10 3 * * * /root/pg_backup.sh`, 4개 DB, 10일 보관).
체크리스트에 미완료로 남아 있어 정리했다. 다만 백업이 **같은 서버에만** 있어 서버가 죽으면 같이 죽는다.

---

## 사이트를 앱과 연결하며 (2026-09-05)

**Play 링크를 걸지 않기로 한 판단.** 사용자는 "안드로이드, iOS 둘 다 연결"을 요청했다.
개발자 계정으로 로그인된 크롬에서 Play 스토어 페이지를 열어보니 정상적으로 떴다 — 여기서 멈췄으면 링크를 걸었을 것이다.
Play Console 을 직접 확인하니 프로덕션 트랙은 **"아직 프로덕션에 액세스할 수 없습니다"** 상태였고,
대시보드에 **"현재 12일 동안 참여를 선택한 테스터 12명"** (14일 필요)이라고 적혀 있었다.
즉 스토어 페이지가 보인 건 내가 **테스터/개발자 세션**이기 때문이고, 일반 방문자에게는 404 다.

**교훈**: 로그인된 브라우저에서 "페이지가 뜬다"는 것은 공개 여부의 증거가 아니다.
공개 여부는 **콘솔의 트랙 상태**로 확인해야 한다. 이건 앞서 존재하지 않는 함수 `toggleFav` 를 호출해 놓고
"통과했다"고 보고한 것과 같은 종류의 착각이다 — 확인 대상이 아닌 것을 확인하고 결론을 내렸다.
그래서 안드로이드는 `.store.off` 로 "공개 준비 중"만 표시하고 링크를 넣지 않았다.

**콘솔 자동화에서 또 걸린 것들.**
- 구글 서치콘솔 사이트맵 입력이 안 먹던 진짜 원인은 필드가 아니라 **위에 떠 있던 홍보 툴팁**이었다.
  좌표 클릭이 툴팁에 먹히고 있었다. 툴팁을 닫으니 한 번에 됐다. 도메인 속성은 `sitemap.xml` 이 아니라 **전체 URL** 을 요구한다.
- 다음 검색등록의 `_jsSubmit` 은 URL 6가지 형식을 전부 반려했다. 원인을 못 찾았고,
  검증 함수 소스는 확장 프로그램 필터에 막혀 읽지 못했다. 추측으로 계속 시도하는 대신 사용자에게 넘긴다.
- 네이버 서치어드바이저는 브라우저 두 곳 모두 도메인 접속 자체가 차단된다. 자동화 경로가 없다.

**취소 규정 최종 확인.** `CANCEL_RULES = {warn:3, block:5, block_days:7, window:30}` 를 기준으로
앱·약관·guide·faq(FAQPage JSON-LD 포함) 네 곳이 모두 **3회 경고 / 5회 누적 7일 제한 / 30일 창** 으로 일치한다.

## 2026-09-06 · 관리자 대시보드에서 내린 결정

**정적 사이트에 관리자 화면을 두는 방법.** `massaviet.com` 은 생성기가 찍어 내는 정적 사이트라
서버 쪽 인증이 없다. 페이지를 숨기는 것으로는 아무것도 막지 못한다.
그래서 **접근 통제를 DB 로 내렸다.**
- `app_visit` 은 RLS 를 켜고 **정책을 하나도 만들지 않는다.** 정책 없는 RLS = PostgREST 로 접근 불가.
- 읽기는 `admin_dashboard()`, 쓰기는 `track_visit()` 만 한다. 둘 다 `security definer`.
- 화면은 `admin_dashboard('day', 1)` 을 한 번 불러 보고 통과할 때만 열린다.
  즉 화면이 판단하는 게 아니라 **DB 가 판단한 결과를 화면이 따를 뿐이다.**
- `robots.txt` 의 `Disallow` 와 `noindex` 는 색인을 막을 뿐 보안 장치가 아니다. 그렇게 주석에도 적었다.

`is_admin()` 헬퍼가 이미 있었지만 쓰지 않고 조건을 함수 안에 직접 적었다.
이 함수 하나만 읽어도 누가 볼 수 있는지 보이는 편이 낫다.

**유입량은 없던 데이터라 새로 만들었다.** 물어보지 않고 가입 수로 슬쩍 대체하지 않았다.
`app_visit(visit_date, device_id)` 를 기본키로 둬서 같은 기기가 하루에 몇 번 열어도 한 줄이다.
신규 기기는 컬럼으로 저장하지 않고 `min(visit_date)` 로 계산한다 — 컬럼을 두면 과거를 다시 계산할 수 없다.
개인정보처리방침(앱 + 사이트 3개 언어)에 "이용 통계" 항목을 함께 추가했다. 수집을 늘렸으면 방침도 같이 고쳐야 한다.

**열려 있는 위험 하나.** `track_visit` 은 비로그인도 부를 수 있어야 해서 anon 에 실행 권한을 줬다.
임의의 `device_id` 로 반복 호출하면 행을 부풀릴 수 있다. 지금은 막지 않았다 —
회원가입도 똑같이 열려 있고, 유입 수치가 틀어지는 것 외에 피해가 없다. 문제가 되면 그때 막는다.

**차트를 라이브러리 없이 그린 이유.** Chart.js 를 넣으면 CDN 의존이 하나 늘고, 필요한 건 막대 3종뿐이다.
대신 `height:auto` 인 SVG 는 **viewBox 의 가로세로비가 그대로 화면 높이가 된다.**
1000×210 을 좁은 화면에 그대로 쓰면 차트가 70px 로 납작해진다. 그래서 `innerWidth < 760` 이면 viewBox 를 460 으로 바꾸고,
창 크기가 바뀌면 마지막 응답으로 다시 그린다.

**축 눈금은 반올림해야 한다.** `max*i/3` 을 그대로 찍으면 최대값이 7일 때 "2.333" 이 축에 나온다.

### 이번에도 psql 에서 같은 함정
- **enum 컬럼은 `||` 로 못 붙인다.** `status` 와 `role` 둘 다 enum 이라 `::text` 가 필요하다. `role` 때 이미 겪었는데 또 걸렸다.
- **`group by 1` 에 집계 함수가 섞이면 조용히 실패한다.** `'x'||status||' : '||count(*)` 를 `group by 1` 하면
  "aggregate functions are not allowed in GROUP BY" 다. stderr 가 PowerShell 에서 안 보여서
  **빈 결과를 "데이터가 없다"로 오해할 뻔했다.** count(*) 는 7이라고 나오는데 group by 는 0행인 게 단서였다.
  → 진단 쿼리는 `-A -t` 로 짜내지 말고 그냥 표로 뽑고 `2>&1` 을 붙이는 게 낫다.
- **PowerShell 로 SSH 에 SQL 을 인라인으로 넘기지 말 것.** 괄호·`%`·중괄호가 계속 깨진다.
  스크립트 파일을 `scp` 로 올려서 실행하면 한 번에 된다. 이번 세션에서 세 번 헛돌았다.

### Vercel 은 사실 git 이 연결돼 있다 (메모 정정)
"git 미연결" 이라고 적어 뒀었는데 아니다. 마지막 배포에
`gitSource: {type:"github", repoId:1312255563, ref:"main", sha:...}` 가 붙어 있다.
**웹훅이 안 걸려 자동 배포만 안 될 뿐**이라, 로그인된 vercel.com 탭에서 이렇게 부르면 된다.

```js
await fetch('/api/v13/deployments?forceNew=1', { method:'POST', credentials:'include',
  headers:{'Content-Type':'application/json'},
  body: JSON.stringify({ name:'massa', project:'prj_rXbH3q19JIMQaMMyYsqVP4P4p7Gc',
    target:'production',
    gitSource:{ type:'github', repoId:1312255563, ref:'main', sha:'<origin/main 해시>' } }) });
```
`READY` 가 되면 `massa-seven.vercel.app` 별칭이 자동으로 옮겨 붙는다. `assetlinks.json` 도 함께 간다(확인함).

### 시크릿을 진단하다 흘렸다
`select key, value from app_settings` 로 전체를 뽑는 바람에 `notify.secret` 이 작업 로그에 찍혔다.
바로 회전했다(새 값 200 / 옛 값 401). **그 과정에서 `/root/massa_digest.sh` 에 시크릿이 박혀 있다는 걸 놓쳤다** —
회전만 하고 끝냈으면 다음 날 아침 다이제스트가 조용히 401 로 죽었을 것이다.
회전 스크립트가 다이제스트 스크립트를 다시 쓰도록 고쳤다.
교훈: **설정 테이블을 통째로 뽑지 말고 필요한 키만 뽑을 것.**

## 2026-09-06 · GoTrue 허용 목록 글롭과 PKCE

**`*` 는 `/` 를 넘지 못한다.** `https://massaviet.com/*` 로는 `/admin/` 에 못 간다.
하위 경로가 있으면 `**` 를 써야 한다. 걸러지면 GoTrue 는 조용히 **referer 로** 되돌려 보내는데,
오류가 안 나서 "왜 엉뚱한 데로 갔지"로만 보인다. `docker logs massa-auth` 의 `path:/callback` 줄에
`referer` 가 찍히는 게 유일한 단서였다.

**supabase-js 의 흐름 방식을 기본값에 맡기지 말 것.** 이번에 암시적 흐름으로 붙어서
`#access_token=eyJ...` 이 주소창에 그대로 남았고, 사장님이 그 주소를 복사해 보내면서
관리자 액세스 토큰이 대화 기록에 들어갔다. `flowType: 'pkce'` 를 명시하면 `?code=` 만 남고
그건 1회용에 code_verifier 없이는 못 쓴다.

**JWT 는 취소되지 않는다.** 세션·리프레시 토큰을 지워도 이미 발급된 액세스 토큰은
만료까지 유효하다. `JWT_SECRET` 을 갈면 무효화되지만 anon/service 키가 같은 비밀로 서명돼 있어
전부 재발급·재배포해야 한다. 만료가 1시간이라 이번엔 하지 않았다.
**앞으로 노출 사고가 나면 남은 만료 시간을 먼저 계산하고 판단할 것.**

## 2026-09-06 · 수수료를 등급으로 나눌 때 지킨 것

**요율은 예약에 굳힌다.** `bookings.fee_rate` 에 예약이 들어온 순간의 요율을 트리거로 박는다.
이렇게 하지 않으면 등급을 바꾸는 순간 **이미 마감한 지난달 정산서 금액까지 바뀐다.**
마사지사가 "지난달에는 이 금액이라고 했잖아요" 라고 할 때 대답할 말이 없어진다.

**요율이 섞이면 합계에 한 번 곱하면 안 된다.** 예약별로 반올림해서 더해야 한다.
실제로 20/15/10% 가 섞인 5건 표본에서 옛 방식은 **166,667₫ 를 더 걷는 것으로 계산**됐다.
`close_settlement_cycle`·대시보드·운영 콘솔 세 군데 모두 고쳤다.

**대체 요율은 가장 높은 값(20%)으로 뒀다.** 등급을 못 찾았을 때 낮은 값을 쓰면 조용히 덜 걷는다.
높은 값을 쓰면 눈에 띄어서 고치게 된다.

**10% 승급은 자동으로 하지 않는다.** 기준(최근 30일 완료 20건 + 평점 4.7)을 넘으면
정산 화면에 "우대 10% 후보입니다" 라고 뜨기만 하고, 올리는 것은 사람이 누른다.
자동이면 실적이 떨어진 달에 요율이 말없이 올라가고, 그건 통보 없는 인상이다.

**등급 버튼은 새 화면을 만들지 않고 정산 화면 안에 넣었다.** 돈 이야기를 하는 자리에서 바꾸는 게 맞고,
화면을 하나 더 만들면 사이드바·라우터까지 건드려야 한다.

### psql 시험 스크립트에서 또 당한 것
`bookings.scheduled_at` 이 NOT NULL 인데 빼먹어 insert 가 실패했고,
`\gset` 이 안 돌아 뒤따르는 `:'bk1'` 이 전부 구문 오류가 났다. **그런데 앞의 몇 항목은 "통과"처럼 보였다.**
`\set ON_ERROR_STOP off` 로 돌리면 실패해도 계속 가므로, 출력에 오류가 섞여 있는지 반드시 눈으로 볼 것.
다행히 실패한 insert 의 DETAIL 에 `0.2000` / `0.1000` 이 찍혀 트리거가 도는 건 우연히 보였다.

## 2026-09-08 · 마사지사 개인 가격에서 지킨 것

**가격 칸을 `provider_services` 에 붙이지 않았다.** 그 표에는
`FOR INSERT WITH CHECK (true)` 정책이 살아 있어서 인증만 되면 누구나 행을 넣을 수 있다.
거기 금액 칸을 두면 **남의 프로필 가격을 끼워 넣을 수 있다.**
새 표 `provider_price` 를 만들고 RLS 를 켠 뒤 **정책을 하나도 만들지 않았다.**
PostgREST 로는 아무도 못 읽고 못 쓴다. security definer 함수로만 오간다.
수수료 등급([[fee_tier]])에서 쓴 것과 같은 방식이다.

**손님 화면이 보낸 금액을 믿지 않는다.** `trg_freeze_booking_amount` 가 예약을 받을 때
`service_id` 로 서버에서 다시 계산해 `amount_vnd` 를 덮어쓴다.
시험에서 9,999,999₫ 를 보내도 500,000₫ 으로, 1₫ 를 보내도 600,000₫ 으로 들어갔다.
예전에 코스를 못 찾으면 850,000₫ 을 임의로 물리던 자리가 바로 여기다.
이제 화면이 무엇을 보내든 청구 금액은 서버가 정한다.

**상한은 승인할 때 한 번 더 본다.** 요청은 통과했는데 그 사이 기본가나 배수가 바뀌면
범위를 벗어난 값이 승인될 수 있다. `admin_review_price` 가 승인 직전에 다시 검사한다.
`effective_price` 도 읽을 때마다 `[기본가, 기본가×배수]` 로 자른다.
배수를 나중에 2배 → 1.5배로 낮춰도 이미 승인된 가격이 그대로 청구되지 않는다.

**가격을 비우는 것은 승인 없이 바로 반영한다.** 내려가는 쪽이라 손님에게 불리하지 않다.
올리는 것만 승인을 받는다.

### 파트너 판정이 반쪽이었다 (이번에 드러남)
`loadAccount()` 는 `profile_id` 만 보고 파트너 여부를 정했다. 그런데 실제 데이터는
**승인 마사지사 21명 중 `profile_id` 보유 0명, `owner_id` 보유 7명**이다.
`myProviders()` 는 `.or('profile_id.eq…,owner_id.eq…')` 로 둘 다 보는데 판정만 안 봤다.
그래서 예약 관리·내 입금 현황·매출·스케줄·채팅·GPS 등 **파트너 메뉴 전체가 숨겨져 있었다.**
새 화면을 만들다가 "왜 안 뜨지" 하고 뒤져서 찾았다.
**두 곳에서 같은 판정을 하면 반드시 같은 조건을 써야 한다.**

### psql `\gset` 은 또 첫 줄에서 조용히 무너진다
`where profile_id is not null` 로 대상을 뽑았는데 해당자가 0명이라
`no rows returned for \gset` 한 줄만 뜨고, 뒤따르는 12개 시험이 전부 구문 오류가 났다.
**그런데 `:'cus'` 처럼 앞에서 성공한 변수는 정상 치환돼서 일부 항목은 "통과"처럼 보였다.**
출력 맨 윗줄을 먼저 볼 것. 지난번과 똑같이 당했다.


---

## Vercel 탈출을 왜, 어떻게 하기로 했나 (2026-09-15)

### 계기
스토어의 마케팅 URL 이 `massa-seven.vercel.app` 인 것을 사장님이 짚었다.
"vercel 안 쓰려고 도메인 만든 건데" — 링크만 바꾸는 건 답이 아니었다.

### 그때까지 잘못 알고 있던 것
`massaviet.com` 이 있으니 앱도 거기 있는 줄 알기 쉽다. 아니다. 실제 구조는 이렇다.

| 주소 | 실체 | 내용 |
|---|---|---|
| massaviet.com | VPS 141.164.46.88, Caddy | 소개 사이트 11페이지 × 3언어 (`site/`) |
| massa-seven.vercel.app | Vercel | **앱 본체** — 저장소 루트의 index.html·admin.html 등 |
| app.massaviet.com | 없음 | 이번에 만들 주소 |

안드로이드 앱은 Vercel 주소를 감싼 TWA 라, **앱을 켜면 그 주소에 접속한다.**
그래서 마케팅 URL 만 바꾸면 눈에 보이는 곳만 가려지고 Vercel 은 계속 쓴다.

### 고른 길
세 가지를 놓고 사장님이 **"앱을 VPS 로 완전 이전"** 을 골랐다.
- 링크만 교체 → 싸지만 목표 미달
- Vercel 커스텀 도메인 → 주소만 내 것, 인프라는 여전히 Vercel
- **VPS 완전 이전 → Vercel 의존도 0** ← 선택

### 이 작업의 진짜 위험
코드 옮기는 건 쉽다. 위험한 건 **origin 이 바뀐다**는 사실 자체다.

1. **이미 설치된 안드로이드 앱은 옛 주소를 본다.** 업데이트를 받기 전까지.
   Vercel 을 먼저 끄면 그 사람들 앱이 빈 화면이 된다. **옛 주소를 한동안 같이 살려 둔다.**
2. **소셜 로그인 리디렉트는 origin 단위로 등록돼 있다.** 구글·카카오·애플 세 콘솔에
   새 주소를 추가하지 않으면 로그인만 조용히 깨진다. 카카오 콘솔은 자동화가 안 된다 —
   사장님이 직접 해야 한다 ([[kakao-console-automation]] 과 같은 이유).
3. **TWA 는 assetlinks.json 지문이 맞아야 주소창이 안 뜬다.** 새 주소에도 같은 지문
   2개(업로드 키 + Play 서명 키)가 그대로 나와야 한다. 틀리면 앱이 브라우저처럼 보인다.

### 순서를 이렇게 잡은 이유
새 주소를 먼저 띄우고 **두 주소를 동시에 살린 채** 전부 검증한 다음에 안드로이드를 갈아탄다.
반대로 하면(안드로이드부터) 문제가 생겼을 때 되돌릴 방법이 심사 한 번을 더 기다리는 것뿐이다.

검증(V3)에서 하나라도 막히면 V4(안드로이드 재빌드)로 넘어가지 않는다. 심사는 되돌리기가 비싸다.

### 아직 안 정한 것
- 앱 주소를 `app.massaviet.com` 으로 할지 `massaviet.com/app` 으로 할지 →
  서브도메인으로 잡았다. 경로 방식은 소개 사이트와 서비스워커 scope 가 겹친다.
- Vercel 프로젝트를 언제 끌지 → Play 통계에서 구버전 비중을 보고 정한다. 지금은 건드리지 않는다.


---

## GoTrue 허용목록의 `/*` 와 `/**` 는 다르다 (2026-09-15)

### 무슨 일이 있었나
SITE_URL 을 `massa.moahagwon.com` → `app.massaviet.com` 으로 옮겼더니,
**옛 주소의 재설정 링크가 튕기기 시작했다.** 허용목록에는 `https://massa.moahagwon.com/*` 이
분명히 들어 있는데도 그랬다.

### 원인
GoTrue 는 **SITE_URL 을 언제나 허용한다.** 허용목록과 별개다.
그래서 옛 주소는 그동안 허용목록 덕에 통과한 게 아니라 **SITE_URL 이라서** 통과하고 있었다.
SITE_URL 을 옮기는 순간 그 우산이 사라졌고, 남은 `/*` 만으로는 `/reset.html` 을 못 받았다.

잘 되던 항목들을 보니 답이 있었다. `massaviet.com` 과 `app.massaviet.com` 은
`/*` 와 `/**` 를 **둘 다** 갖고 있었다. 나머지는 `/*` 뿐이었다.

| 주소 | 전 | 후 |
|---|---|---|
| app.massaviet.com/reset.html | 통과 | 통과 |
| massa.moahagwon.com/reset.html | **튕김** | 통과 |
| admin.moahagwon.com/index.html | **튕김** (원래 깨져 있었다) | 통과 |
| evil.example.com | 튕김 | 튕김 |

### 덤으로 찾은 것
`admin.moahagwon.com` 도 `/*` 뿐이었다. 즉 **운영 콘솔의 비밀번호 재설정 링크는
이 작업 전부터 이미 깨져 있었다.** SITE_URL 우산을 받지 못하는 주소였기 때문이다.
아무도 눈치채지 못한 건 관리자가 재설정을 쓸 일이 없어서였을 것이다.

### 다음에 지킬 것
**호스트를 허용목록에 넣을 때는 `/*` 와 `/**` 를 같이 넣는다.** 하나만 넣으면
지금은 SITE_URL 이 가려 주더라도 SITE_URL 이 바뀌는 날 조용히 깨진다.
그리고 이 종류의 고장은 **에러가 안 난다.** 그냥 엉뚱한 곳으로 간다.
확인은 `scripts/vps-diag-allowlist.sh` 로 한다 — `/auth/v1/verify` 의 Location 헤더를 본다.

---

## Vercel 을 프록시로 바꿨다 (2026-09-30)

### 왜
플레이 프로덕션이 승인돼 게시 직전이었는데, 확인해 보니 **출시되는 안드로이드 TWA 가 여는 주소는
`massa-seven.vercel.app`** 이었다(APK 문자열에서 5회 확인). 그런데 그 Vercel 프로젝트는
**9월 10일 이후 배포가 멈춰 있었다.** GitHub 연동이 커밋을 물지 않는다 — 오늘 푸시한
`37f9159` 도 자동 배포가 안 떴다. 그대로 게시했으면 새 사용자는 3주 묵은 화면,
즉 허위 인증 마크 22개와 허위 별점 1,775건을 그대로 봤을 것이다.

### 무엇을 했나
Vercel 배포에 **파일 두 개만** 올렸다. 앱 파일은 하나도 올리지 않았다.

```
vercel.json                    라우팅 규칙
.well-known/assetlinks.json    TWA 검증 파일
```

```json
{ "routes": [
    { "handle": "filesystem" },
    { "src": "/(.*)", "dest": "https://app.massaviet.com/$1" } ] }
```

filesystem 단계에서 잡히는 건 assetlinks 뿐이고, 나머지 모든 경로는 VPS 로 넘어간다.

### 반드시 지킬 두 가지
1. **리다이렉트가 아니라 프록시(rewrite)여야 한다.** 주소가 `app.massaviet.com` 으로 바뀌면
   TWA 의 출처 검증과 GoTrue 허용목록이 한꺼번에 깨진다. 검증할 때 `num_redirects:0` 을 꼭 본다.
2. **assetlinks 는 프록시에 맡기지 않고 Vercel 에 직접 둔다.** TWA 가 앱을 여느냐 브라우저를
   여느냐가 여기에 달렸다. 프록시가 잠깐 죽어도 이건 살아 있어야 한다.

`.vercelignore` 로 앱 파일이 다시 올라가는 걸 막아 뒀다. 앱 파일이 같이 올라가면
filesystem 단계에서 그게 먼저 잡혀 프록시가 조용히 무력화된다.

### 결과
세 주소가 같은 내용을 준다. 앞으로 VPS 에 배포하면 Vercel 쪽도 자동으로 따라온다.
**Vercel 이 배포되든 말든 상관없어졌다.** 이게 #62 Vercel 탈출의 실질적 완료다.
남은 건 나중에 TWA 를 `app.massaviet.com` 으로 다시 빌드하는 것뿐인데,
그건 새 버전 심사라 게시가 끝난 뒤에 한다.

### 검증
`scripts/vps-test-vercel-proxy.sh <host>` — 200·리다이렉트 0·새 문구·assetlinks 지문·
하위 경로 7개·비밀 파일 404 를 한 번에 본다. 미리보기에서 먼저 돌리고 별칭을 붙였다.


## 아이폰 푸시를 어떻게 붙였나 (2026-10-08)

### 구조
예약 트리거 / 공지 RPC → `notifications` 행 → (문장 단위 트리거가 pg_net 으로) `send-push` 호출
→ `claim_unpushed_notifications()` 가 `pushed_at` 을 찍으며 한 번만 내줌 → 그 사람의 `push_tokens` 로 APNs.
pg_net 호출이 빠질 때를 대비해 VPS 크론이 1분마다 같은 함수를 부른다(`/root/massa_push.sh`, 로그는 보낼 게 있을 때만 `/var/log/massa_push.log`).
**알림함과 푸시가 같은 행을 쓴다** — 푸시만 따로 쌓는 테이블을 만들지 않았다. 앱 알림함·실시간 토스트가 그대로 같이 동작한다.

### 어떤 이벤트에 보내나 — 실제 코드 흐름을 보고 정했다
- 앱은 예약을 `status: 'confirmed'` 로 **바로 넣는다**(index.html submitBooking). 그래서 "새 예약" 알림은 상태와 무관하게 INSERT 에 건다.
- 손님에게: 확정(requested→confirmed, 파트너 수락), 출발(on_the_way — 지금 UI 엔 버튼이 없지만 요청 범위라 넣음),
  **완료**(평가 요청 — 지금 흐름에서 실제로 일어나는 몇 안 되는 변화라 넣음), 취소 중 `cancelled_by <> 'customer'`
  (파트너 거절은 cancelled_by 가 비어 있고, 노쇼는 'provider', 관리자 취소도 비어 있다).
- 손님 본인 취소는 손님에게 안 보낸다. 대신 (같은 날 추가 요청으로) 마사지사 계정 owner_id·profile_id 에
  `booking_cancelled_by_customer` "손님이 예약을 취소했습니다" 를 보낸다. 관리자에게는 보내지 않는다(요청 대상이 마사지사뿐).
  DB 트리거·send-push 제목 표만 바꾼 것이라 **앱 재빌드 없이 바로 동작한다**. 알림함 제목 번역(DICT)만 다음 빌드(1.0.11)에 실린다.
- 새 예약 수신자: `providers.owner_id` 와 `profile_id` 둘 다(RLS 가 둘 다 마사지사로 인정한다) + 관리자 전원. UNION 으로 중복 제거.

### 문구·언어
- DB 의 제목은 **index.html DICT 에 이미 있는 한국어 문장**을 그대로 쓴다 → 알림함에서 translateTree 가 그 사람 언어로 바꾼다.
  본문은 `예약번호 · MM/DD HH24:MI(하노이)` 라 언어와 무관하다.
- 푸시 제목은 토큰에 저장한 화면 언어(`push_tokens.lang`)로 send-push 가 고른다. vi·ko 외(en·zh·ja)는 영어.
  `profiles.preferred_language` 는 앱이 갱신하지 않아 쓸 수 없었다.
- 공지는 관리자가 쓴 문장 그대로 보낸다(번역 없음).

### 시크릿
send-push 는 notify-admin 과 같은 `NOTIFY_SECRET` 을 쓴다. 트리거는 `app_settings('push')` 에서 URL·시크릿을 읽고,
그 값은 스키마가 `app_settings('notify')` 에서 서버 안에서 복사한다 — 시크릿이 화면이나 저장소에 나오지 않는다.
APNs 키는 VIBI 와 같은 팀 키(HS4BHJFLR2, Sandbox & Production)라 `/root/vibi/.env` 의 세 줄을 그대로 복사했다.

### 시험 방법
- DB: `scripts/test_push.sql` — 전부 트랜잭션 안, 끝에 rollback. pg_net 대기열 행도 같이 사라진다.
- APNs: 실제 손님 토큰은 절대 쓰지 않는다. 관리자 계정에 **가짜 토큰**을 넣고 알림 한 건 → `BadDeviceToken` 이면
  키·팀 인증은 통과한 것(키가 틀리면 403 InvalidProviderToken 이 난다). 토픽까지의 최종 확인은 실기기 수신으로 한다.

### 주의
- 한 시간 넘게 묵은 알림은 푸시하지 않는다(서버가 오래 멈췄다 살아났을 때 철 지난 푸시 폭탄 방지). 알림함에는 남는다.
- 세션 만료로 로그아웃되면(사용자가 로그아웃을 누르지 않으면) 토큰이 옛 계정에 남는다. 다음 로그인 때 새 계정으로 옮겨진다.
- `scripts/test_fee_tier.sh` 처럼 실제 예약 행을 넣는 시험은 이제 관리자에게 "새 예약" 알림을 만든다.
- 별건 발견(손대지 않음): `submitBooking()` 이 날짜를 `2026-06-${day}` 로 만든다 — 달이 6월로 박혀 있다.
  조사 결과: 날짜 칩 자체가 마크업에 고정된 와이어프레임이다(index.html 741~747, `토 6`~`금 12` = 2026년 6월 6~12일, 기본 선택 7).
  JS 로 다시 그리는 코드가 없다. 그래서 오늘(10/08) 누가 예약해도 2026-06-06~12 중 하루로 저장된다
  (기본값이면 `2026-06-07T20:00+07:00` = `2026-06-07T13:00:00Z`, 이미 지난 날짜). admin.html 2011 에도 같은 코드가 있다.
  지금까지 예약이 0건이라 잘못 저장된 실데이터는 없다. → 같은 날 사장님 승인으로 수정(아래).

## 예약 날짜 칩을 하노이 기준으로 그리기 (2026-10-08)
- 날짜 계산은 `now + 7시간` 의 UTC 연월일을 쓴다. 하노이는 서머타임이 없어 이 방식이 늘 맞고, 기기 시간대(한국 폰 등)에 흔들리지 않는다.
- 저장값은 화면 글자에서 파싱하지 않는다. 칩의 `data-date` 를 쓴다 — "번역한 텍스트에서 숫자를 긁지 말 것"(08-29 교훈)과 같은 이유.
  화면의 '일' 숫자는 `selectedDayNum()` 이 그대로 읽어 예약 확인 화면에만 쓴다.
- 칩은 시간 화면에 들어갈 때(`go('time')`) 다시 그린다. 아이폰 앱은 백그라운드에서 며칠 살아 있을 수 있다.
- 지난 시각 차단: 처음엔 지시대로 넣지 않았다가 사장님 승인으로 추가했다. `isBookable(iso, now)` = 예약 시각 ≥ 지금 + 30분.
  30분은 마사지사 이동 여유. 비교는 절대 시각(ISO)끼리라 기기 시간대와 무관하다. 막히면 알림창을 띄우고 시간 화면으로 돌려보낸다
  (칩도 그때 다시 그려진다). 관리자 콘솔의 상태 변경(adminSetBooking 등)은 다른 경로라 영향 없다.
  화면에서 미리 막지 않고 저장 직전에만 막는다 — 시간 고르는 UI 를 바꾸지 않는 최소 수정.
- index.html 과 admin.html 의 `hanoiWeek` 는 글자까지 같아야 한다 — `scripts/test_hanoi_week.js` 가 둘을 비교한다.

## profiles 자기 권한 상승 차단 (2026-10-08)

### 구멍
`profiles_self_update` 정책에 컬럼 제한이 없고 anon·authenticated 에 테이블 단위 UPDATE/INSERT 가 있었다.
로그인만 하면 자기 `role` 을 `admin` 으로 바꿔 `is_admin()` 을 통과하고, `cancel_count`·`no_show_count`·
`booking_blocked_until` 을 지워 노쇼 제재를 풀 수 있었다. (적용 전 시험이 FAIL 로 재현)

### 고친 방법
- 테이블 단위 INSERT/UPDATE 회수 → `full_name, phone, gender, nationality, terms_agreed_at, privacy_agreed_at,
  marketing_agreed_at, terms_version` 만 UPDATE 재부여. INSERT 는 앱에 경로가 없어 다시 주지 않았다.
  (테이블 권한이 남아 있으면 컬럼 revoke 가 먹지 않는다 — KBizV 0022 와 같은 방식)
- 제재 값은 `refresh_customer_penalty(p_customer)` (security definer) 가 예약 기록으로 다시 세서 저장한다.
  규칙은 앱 CANCEL_RULES 그대로(30일·1시간·5회→7일). 부를 수 있는 사람: 본인, 그 손님 예약을 맡은 마사지사, 관리자.
  파트너의 `markNoShow` 는 원래 RLS 때문에 손님 행 수정이 조용히 실패하고 있었는데 이걸로 실제로 기록된다.
- 시험: `scripts/test_profiles_role_lock.sql` (롤백). REST 확인은 임시 계정으로 하고 바로 지웠다.

### 남은 것 (손대지 않음)
- **auth.users 에 가입 트리거가 없다.** `handle_new_user()` 함수는 있는데 걸린 트리거가 0개.
  VPS 이전 때 auth 스키마 트리거가 안 따라온 것으로 보인다. 8/27 이후 가입 9명이 profiles 행이 없어
  프로필 수정·약관 동의 저장·제재 기록이 전부 0행 처리된다. → 아래에서 트리거 복구 + 9명 백필 완료
- 아이폰 앱은 index.html 을 내장하므로 RPC 호출은 다음 빌드부터. 옛 빌드의 자기 취소 페널티 기록은 403 으로 조용히 실패한다.
- 예약 제한은 여전히 앱에서만 검사한다(`ensureNotBlocked`). bookings INSERT 정책은 제재를 보지 않는다.
- `bookings_customer_update` 가 손님에게 자기 예약의 모든 컬럼(no_show_at·cancelled_at·amount_vnd·is_paid 등) 수정을 허용한다.
- `providers_owner_update` 가 마사지사에게 자기 행의 모든 컬럼(is_verified·fee_tier·penalty_level·suspended_until·application_status 등) 수정을 허용한다.
- 관리자 `unblockCustomer` 는 profiles 에 관리자 UPDATE 정책이 없어 원래부터 동작하지 않는다. → 아래에서 해결

## 가입 트리거 복구 + 백필 + 관리자 예약 제한 해제 (2026-10-08)

- 원인: `handle_new_user()` 함수는 남아 있고 `auth.users` 트리거만 없었다(VPS 이전 때 auth 스키마 트리거 누락).
  `scripts/profiles_signup_trigger.sql` 이 함수를 다시 만들고 `on_auth_user_created` AFTER INSERT 트리거를 건 뒤,
  같은 매핑으로 빠진 회원을 백필한다(on conflict do nothing — 몇 번 돌려도 같다).
- 매핑: `full_name` = 메타데이터 full_name → name → '' , `phone` = auth.users.phone → ''. `preferred_language` 등은 기본값.
- **role 은 메타데이터에서 절대 읽지 않는다.** 항상 컬럼 기본값 customer. 앱 signUp 은 메타데이터를 보내지 않고,
  마사지사 여부는 `providers.profile_id/owner_id` 로 판단하며, admin·reviewer 는 서버에서만 바꾼다.
  화이트리스트로 provider 를 허용할 이유도 없어서 아예 매핑하지 않았다.
- profiles 에는 트리거가 하나도 없다 → 백필은 notifications 를 만들지 않는다. `push_outbox` 테이블은 이 DB 에 없다.
  운영 적용 결과: profiles 없는 회원 9 → 0, admin 1 → 1, notifications 3 → 3.
- 관리자 해제는 `admin_unblock_customer(p_customer)` (security definer, `is_admin()` 아니면 42501) 가
  `booking_blocked_until=null, cancel_count=0, no_show_count=0` 으로 지운다. 기존 unblockCustomer 와 같은 의미.
  주의: 이후 `refresh_customer_penalty` 가 돌면 30일 예약 기록으로 횟수를 다시 센다(5회 이상이면 다시 7일 제한).
- 시험: `scripts/test_profiles_signup_trigger.sql` — 마이그레이션의 begin/commit 줄을 sed 로 지운 본문을
  컨테이너 `/tmp/profiles_signup_body.sql` 로 넣고 돌린다(전체 롤백).

## 예약·제공자 행 권한 잠금 (2026-10-08)

- 컬럼 GRANT 가 아니라 BEFORE 트리거(`trg_booking_guard`, `trg_provider_guard`)로 막는다. 관리자도 같은 authenticated
  역할이라 GRANT 로는 손님·관리자를 못 가르고, '값이 실제로 바뀐 칸'(`changed_columns(old,new)`)만 보면
  구 앱이 같은 값을 다시 보내는 요청(현장 결제 확정의 `is_paid:false`·같은 금액)도 통과한다.
- 통과: `current_user` 가 authenticated/anon 이 아닌 경우(service_role 엣지 함수, postgres 소유 보안정의자 함수), `is_admin()`,
  providers 는 `is_reviewer()`(관리자·심사자). 트리거 함수는 보안정의자가 아니다 — current_user 로 판단하기 때문.
- bookings 손님: 취소(대기·확정 → cancelled, `cancelled_at=now()`·`cancelled_by='customer'` 서버가 덮어씀), `payment_method`, 쿠폰
  (보유·미사용·유효 쿠폰 한 번만, `discount_vnd` 는 서버 계산). is_paid·amount_vnd·노쇼·기타 칸은 42501.
- bookings 담당 마사지사: status·accepted/completed/rejected/cancelled_at·no_show_at·reject/cancel_reason·cancelled_by 만.
  기록 시각은 비어 있을 때 한 번만, 값은 `now()`. 끝난 예약(cancelled·completed·no_show)은 못 바꾼다.
- bookings INSERT(관리자 외): `booking_blocked_until > now()` 면 42501 + hint `booking_blocked` + 하노이 시각 안내.
  결제·기록 칸·쿠폰이 있거나 status 가 requested/confirmed 가 아니거나 service_id 가 없으면 거부. fee_rate 는 null 로 비워 `trg_freeze_fee_rate` 가 채운다.
- providers 본인: display_name·photo_url(s)·bio·service_area·phone·business_hours·is_active·위치(lat/lng/last_*)·반려 재제출(rejected→pending, reject_reason null)만.
  정지 중(`suspended_until > now()`)에는 is_active 를 켤 수 없다. INSERT 는 pending·표시 없음·fee_tier 기본값·본인 id 로만.
- 거절 누적은 `refresh_provider_penalty(p_provider)` — 30일 거절 수로 단계 계산, **단계는 올리기만**(신고 제재를 이 함수로 지우지 못하게).
  내리는 것은 관리자 clearPenalty. 앱 문구 '거절을 줄이면 회복됩니다' 는 이제 자동이 아니다.
- 결제창 QR·이체·카드는 가짜 결제다(돈이 오가지 않음). 이제 결제 수단만 저장하고 is_paid 는 서버(토스 승인)·관리자만 바꾼다.
- 알려진 미해결: createStaff(샵 직원 추가)는 중복 신청 가드 때문에 원래도 실패하던 경로이고, 이제 승인 상태 INSERT 도 막힌다.
  user_coupons 는 손님이 자기 행을 자유롭게 쓴다(is_used 되돌리기 가능).
- 시험: `scripts/test_bookings_providers_lock.sql`(롤백, 예약 INSERT 알림도 롤백으로 사라짐),
  REST: `scripts/vps-test-bookings-providers-lock.sh`(임시 계정, 시험 예약은 session_replication_role=replica 로 넣어 알림 없음).

## 거절 제재 자동 회복 + 쿠폰함 잠금 (2026-10-08, 사용자 결정)

- 위 절의 '단계는 올리기만' 은 바뀌었다. 이제 단계 = greatest(최근 30일 거절 수로 계산한 단계, `providers.penalty_floor`).
  오래된 거절이 30일을 넘기면 내려가고, 관리자·신고 제재로 준 단계 아래로는 내려가지 않는다.
- `penalty_floor` 는 따로 쓰지 않는다. 관리자·심사자가 앱에서 `penalty_level` 을 바꾸면 트리거(`keep_penalty_floor`)가
  같은 값으로 맞춘다(submitResolve 1~3, clearPenalty 0). 서버 함수(postgres)가 바꿀 때는 하한을 건드리지 않는다.
  적용 당시 penalty_level>0 인 제공자는 0명이라 백필 대상 없음.
- 3단계 정지(3일)는 '새로 3단계에 들어설 때' 또는 `p_after_reject=true`(파트너가 방금 거절)일 때만 건다.
  화면 열기·매일 재계산으로 정지가 늘어나지 않게 하려는 것. 정지가 끝나도 is_active 는 마사지사가 다시 켠다(기존과 같음).
- 회복은 마사지사가 아무것도 안 해도 된다: 매일 호스트 crontab(00:17 UTC) `refresh_all_provider_penalties()`,
  그리고 파트너 예약 화면을 열 때 재계산. 앱 문구 '거절을 줄이면 회복됩니다' 는 이제 사실이라 고치지 않았다(번역 사전에도 없는 문장).
- 쿠폰함: 받기 = 활성·기한 내 쿠폰을 미사용으로만(어떤 쿠폰이든 1인 1회 — 기존 규칙, 신규 가입 전용 제한 같은 건 원래 없다),
  수정 = is_used false→true 만(used_at 은 서버 시각), 삭제 금지. 관리자가 user_coupons 를 직접 발급하는 경로는 없다.
- 쿠폰 사용 처리는 예약에 coupon_id 가 붙는 순간 `trg_booking_coupon_used`(보안정의자)가 한다. 구 앱의 사용 처리 호출은 0행으로 오류 없이 지나간다.
  예약 취소 때 쿠폰 복원 규칙은 기존 코드에 없다 → 만들지 않았다(취소해도 쿠폰은 사용됨으로 남는다).
- 시험: `scripts/test_penalty_recovery_coupon_lock.sql`(롤백), REST: `scripts/vps-test-penalty-coupon-lock.sh`(임시 계정 3개, 관리자 포함).

## 2026-10-14 — 경쟁앱 Glow 대조 후 손본 것들

경쟁앱 Glow(com.glow.mobileApp, Orderdi JSC 하노이, 10만+ 설치)의 실제 화면을
사장님이 폰으로 찍어 보내주셨다. APK 는 뜯지 않았다 — 로그인 UX 질문에 답이 안 되고
현지 경쟁사 제품을 분해하는 법적 노출이 있어서다. 사용자로서 쓴 화면만 봤다.

### 확인한 차이

| 항목 | Glow | massa (고치기 전) |
|---|---|---|
| 로그인 | Google · 전화번호 버튼 2개, 약관 체크박스 | 이메일·비번 입력칸 먼저 + 소셜 3종 |
| 전화 OTP | 기본 수단 | 없음 (서버는 phone:true 로 켜져 있었음) |
| 국적·성별 | 로그인 직후 강제 단계 (건너뛰기 가능) | 계정 탭 안쪽 '추가 정보' |
| 채팅 | 홈 우상단 상시 | 예약 후에만 |
| 결제 | 현금 후불 + WELCOME 쿠폰 자동 | 같음 |
| 장바구니 | 서비스 여러 개 담기 | 한 번에 하나 |

### ★ 접속 제약 (사장님 전달)

사장님이 **지금 한국에 계셔서 Zalo 를 못 쓰신다.** Zalo 인증이 걸린 Glow 내부
화면(예약 완료 이후, 마사지사 메신저 등)은 **확인이 안 된 상태**다.
→ **베트남 가신 뒤 사장님이 직접 보고 추가 수정하기로 함.**
   그때까지 Glow 내부 동선에 대한 추측으로 코드를 고치지 않는다.

### 손본 것

1. 채팅 봇 자동응답 제거 — sendChat 이 1.1초 뒤 sender_role:'provider' 로 가짜 답장을
   DB 에 넣고 있었다. 마사지사가 파트너 채팅을 열면 자기가 한 적 없는 약속이
   자기 이름으로 찍혀 있었다. 데모 코드가 운영에 남아 있던 것.
2. 전화번호 + OTP 로그인 추가.
3. 국적·성별을 가입 직후 단계로 올림.

### 2026-10-14 — 예약이 'requested' 로 바뀌었다 (중요)

고객 앱이 `status:'confirmed'` 로 예약을 바로 만들고 있었다. 그래서 파트너 앱의
수락 버튼은 출시 이래 한 번도 눌린 적이 없다(13건 전부 confirmed, requested 0건).
대체 마사지사 유도를 만들려면 기다릴 상태가 있어야 해서 'requested' 로 바꿨다.

따라오는 결과 — **마사지사가 안 누르면 예약이 떠 있다.** 그게 10분 대체 제안의 이유다.
마사지사가 6명뿐이라 초기에는 사장님이 수락률을 지켜봐야 한다.

수락은 반드시 `accept_booking()` RPC 로만 한다. 앱에서 update 로 하면 두 명이
같은 순간에 누를 때 둘 다 확정된다. DB 에 부분 유니크 색인도 함께 걸어 뒀다.

늦게 누른 사람은 **거절이 아니라 취소**다. reject_count 를 올리면 안 된다.

### 2026-10-14 저녁 — 운영 콘솔 보고 판 것들

**범위 밖 예약이 1건이 아니라 7건이었다.** 14건 중 절반.
예약 place_id 는 14건 다 있었는데 city_code 는 1건뿐이라 탐지가 안 되고 있었다
(vps-booking-region.py 를 사람이 손으로만 돌렸다). 전부 채우고 10분 크론에 걸었다.

  MS-261014-5352  하노이 ← Mins(칸호아)      ★ 1000km 신고 건
  MS-261012-8910  하노이 ← Trang(자라이)
  MS-261012-7411  하이퐁 ← Kun(하노이)
  MS-261011-2230  하이퐁 ← Kun(하노이)
  MS-261011-4667  람동   ← Kun(하노이)
  MS-261011-7537  자라이 ← Thảo(하노이)
  MS-261011-0451  자라이 ← Hồng Trà(하노이)

**"Sao thấy ktv cách tận hơn 1000km" 신고는 계산이 맞았다.**
Mins 는 칸호아고 ward_codes 가 비어 성 중심점(12.24,109.20)을 쓴다.
하노이에서 1,080km. 거리는 재고 있었는데 **정렬에 안 쓰고 있었다.**
→ 가까운 순 정렬 + 50km 경고 · 150km 차단.

**'이름 없음·연락처 없음'은 화면 버그가 아니었다.** 손님 49명 중 48명 이름,
49명 전원 연락처가 있다. 비어 있는 그 한 명이 하필 예약 6건을 했다.
→ 예약 확정 전에 비어 있으면 받는다.

**이상 거래 '1시간 안에 3건 연속'은 정상 동작이다.** 고객별로 제대로 세고 있다.
8910·2392·7805 는 한 손님, 4591·6435·1500 은 tien pham. 둘 다 진짜 3건이다.

ward_codes 가 비어 성 중심점을 쓰는 마사지사 5명 —
Lê Thúy Hiền(다낭) · Mi · Mins · Miu miu(칸호아) · Nguyễn thị thiên trang(호치민).
프엉을 받아 채우면 거리가 정확해진다.

### 2026-10-14 — 시스템 과실 신고 3건·안전 요청 1건 삭제

사장님 판단: 마사지사가 시스템 문제로 요청을 못 받아 생긴 컴플레인이라
마사지사 기록에 남길 이유가 없다. 삭제.

지운 것 — reports 3건(Thế 의 'không đến'·'không thấy nhân viên đâu',
Bem Bem 의 'Sao thấy ktv cách tận hơn 1000km'), safety_alerts 1건(share_location).

되돌릴 수 있다. DB 에 백업 테이블로 떠 뒀다.
  reports_sysfault_backup_20261014
  safety_alerts_sysfault_backup_20261014
복구는 insert into reports select * from reports_sysfault_backup_20261014;

★ 원인은 이미 고쳤다 — 거리순 정렬 + 150km 차단 + 지역 자동 판정 크론.
  같은 일이 또 생기면 그건 새 문제지 이 기록의 연장이 아니다.

### 2026-10-15 — 예약 기록 전부 삭제 (영업 개시 전 상태로)

사장님 확인: **지금까지 실제로 서비스가 이뤄진 건은 한 건도 없다.**
마사봇이 마사지사 이름으로 가짜 답장을 넣는 바람에 손님과 마사지사가 앱 내
메신저를 쓰지 못했고, 마사지사들은 **자기한테 주문이 온 줄도 몰랐다.**
그래서 예약 14건은 전부 허수다. 매출·수수료로 세면 안 된다.

지운 것 — bookings 14건, booking_id 달린 notifications 30건,
sender_role='provider' 인 가짜 메시지 11건.
손님이 직접 쓴 메시지 14건은 남겼다 (사람이 쓴 말이다).

백업 테이블 (되돌릴 수 있다)
  bookings_backup_20261015
  messages_bot_backup_20261015
  reports_sysfault_backup_20261014
  safety_alerts_sysfault_backup_20261014

차단 거리를 150km → **30km** 로 (사장님 지시). 경고는 15km.
FAR_WARN_KM / FAR_BLOCK_KM 두 상수만 고치면 된다.
★ 프엉 중심점으로 재는 거리라, ward_codes 가 빈 마사지사 5명은
  성 중심점을 쓴다 — 30km 면 같은 성 안에서도 막힐 수 있다. 프엉을 받아야 한다.

### 2026-10-15 — 30km 밖은 아예 안 보여 준다

사장님 판단: 30km 를 넘으면 마사지사가 안 간다. 보여 주면 손님이 기다리다 펑크를 맞는다.
→ 위치를 켠 손님에게는 fillList 에서 30km 밖을 **숨긴다**. 숨긴 인원 수는 적어 준다.
   목록 숨김과 예약 차단이 같은 FAR_BLOCK_KM 을 쓴다 — 안 보이는 사람을 예약할 길이
   있으면 안 된다.
   위치를 안 켠 손님에게는 거를 수가 없으니 전부 보여 준다(종전대로 성 기준).
   거리를 모르는 마사지사도 거르지 않는다. '모른다'는 '멀다'가 아니다.

손님 메시지 14건도 삭제 (messages_backup_20261015). 이제 bookings·messages·
reports·safety_alerts 전부 0건. 진짜 0부터 시작한다.

### 2026-10-15 — 창립 멤버 혜택은 '말만' 있었다

사이트에 "첫 20건 수수료 없음"이라고 2주 넘게 적어 두었는데 그걸 세는 코드가
아무 데도 없었다. fee_rate_of 가 등급표만 보고 있었다. 지금 고쳤다.
★ 화면에 카운터만 붙이는 것으로는 부족하다. fee_rate_of 를 고쳐야 실제 청구가 0 이 된다.

세는 기준은 '확정 후 살아 있는 건'이다. 취소·노쇼는 20건에서 깎지 않는다.
BEFORE INSERT 시점이라 그 예약은 아직 없다 → '쌓인 게 20 미만이면 공짜' 로 정확히 20건.

### 마사지사 카드가 사진·이름만 눌렀을 때 열리던 문제

내가 증거 화면을 찍다가 직접 걸렸다. 카드 가운데를 눌러도 아무 일이 없었다.
.tcard 전체에 onclick 을 걸되 .card-fav 와 .bookbtn 은 비켜 가게 했다.

### 2026-10-15 — iOS 는 번들이다 (중요)

codemagic.yaml 이 저장소 루트의 index.html 을 capacitor/www 로 **복사해 앱에 넣는다.**
server.url 설정이 없다. 즉 **iOS 앱은 서버를 보지 않는다 — 재빌드해야 바뀐다.**
안드로이드 TWA 와 웹은 app.massaviet.com 을 실시간으로 본다.

→ 오늘 한 것 전부(봇 제거·수락제·30km·즉시 매칭·날짜 월 표시·국적 시트·카드 클릭)는
   웹·안드로이드에는 반영됐고 **iOS 에는 아직 없다.**

### '날짜에 월 표시' 는 빌드 문제가 아니었다

hanoiWeek() 가 { ymd, day, dow } 만 돌려주고 월을 아예 안 만들고 있었다.
화면도 dow + day 만 그렸다. 코드에 없던 것이지 빌드가 안 된 게 아니다. 오늘 넣었다.

### 지금 받기 (즉시 매칭)

'베타 오픈 후 순차 제공' 안내를 지우고 진짜로 만들었다. 가정 두 가지 —
  1) 시간은 '지금 + 60분' (INSTANT_LEAD_MIN). 이동 시간이 필요하다.
  2) 가까운 5명(INSTANT_FANOUT)에게 동시에 보낸다. 먼저 수락하는 사람이 간다.
10분 기다렸다 퍼뜨리던 것을 처음부터 퍼뜨리는 것뿐이라 뒤의 기계(accept_booking)는 그대로다.
숫자 두 개만 고치면 조절된다.

### 2026-10-15 — providers.phone 에는 번호를 넣지 않는다 (내 제안이 틀렸다)

내가 "신청서 번호를 providers.phone 에도 같이 넣자"고 제안했는데 틀렸다.
`strip_provider_phone` 트리거가 **일부러** 항상 null 로 지우고 있었다.
주석: "연락처의 정본은 provider_kyc.contact 다".

이유가 맞다 — providers 는 손님 앱이 읽는 테이블이고 provider_kyc 는 관리자만 읽는다.
번호를 providers 로 옮기면 개인정보가 샌다. 백필을 시도했지만 트리거가 다 막았다(다행).
guard_provider_kyc 에서 phone 채우는 부분도 뺐다.

→ 로스터는 admin_provider_list() 안에서 kyc.contact 를 읽는다. 그게 올바른 길이다.
→ index.html 1821줄의 `isAdminUser() && p.phone` 전화 표시는 영영 안 뜬다
   (providers.phone 이 항상 null). 별개 문제로 남겨 둔다.

### 서류 자물쇠 (sql-kyc-lock.sql)

필수 네 가지 — 연락처 · 신분증 앞면 · 신분증 뒷면 · 계좌번호.
승인으로 **바뀌는 순간**과 is_active 가 **켜지는 순간**에만 본다.
끄기·반려는 언제나 허용한다. 기존 행은 다른 칸을 고쳐도 안 걸린다.
Kun 은 사장님 결정으로 그대로 두되, 한 번 끄면 서류 없이는 다시 못 켠다.
화면(심사 카드)의 lack 목록도 같은 네 가지로 맞췄다 — 기준이 다르면
승인 버튼은 눌리는데 저장이 거부된다.

### 2026-10-15 — 채팅은 마사지사가 먼저 건다 (사장님 방침)

손님이 먼저 말을 걸게 두면 안 된다. 수락한 마사지사가 재확인 메시지를 보내는 것이 맞다.
Glow 도 그렇게 돈다. 내가 "손님이 먼저 걸 가능성이 높다"고 한 건 방침과 어긋났다.

세 겹으로 만들었다 —
  1. DB  guard_first_message : sender_role='customer' 인데 그 상대에게서 온 메시지가
     하나도 없으면 거부. 화면을 우회해도 안 들어간다.
  2. 파트너 : accept_booking 성공 직후 확인 메시지 창이 뜬다 (베트남어 초안 채워져 있음).
     '나중에'로 닫으면 예약 카드에 "⚠ 확인 메시지를 아직 안 보냈습니다 · 지금 보내기"가 붙는다.
  3. 고객 : chats_opened() 로 '말 걸어 온 마사지사' 목록을 받아, 그 사람에게만 💬 채팅 버튼.
     아니면 "테라피스트가 먼저 연락드립니다." 예약 완료 화면의 채팅 버튼은 아예 없앴다.

★ 왜 이게 중요한가 — 오늘 지운 신고 두 건이 바로 이 공백에서 나왔다.
  손님은 올지 안 올지 모른 채 기다리다 "안 왔다"고 신고했다. 한 줄이면 막을 수 있었다.

### 2026-10-15 저녁 — '신청'과 '예약'을 가른다 + 600km 사고의 진짜 원인

사장님 방침: 손님이 넣으면 **신청**, 마사지사가 수락해야 **예약**이다.

오늘 두 건이 들어왔는데 status='confirmed' 인데 accepted_at 이 비어 있었다.
아무도 수락하지 않았다 — 옛 iOS 앱(1.0.13)이 confirmed 로 바로 넣은 것이다.
group_id 없음 · 손님 이름/연락처 없음 → 오늘 넣은 새 코드를 하나도 안 탔다.

★ 교훈 두 번째 — 화면에만 둔 규칙은 규칙이 아니다.
  30km 검사를 index.html 에만 넣었더니, 옛 앱에서 하노이 손님이 다낭 마사지사를
  603km 밖에서 두 건 신청했고 그대로 들어왔다. 서버에 아무 방어가 없었다.

서버에 건 자물쇠 두 개 —
  1. guard_booking_write : 손님이 만드는 예약은 무조건 status='requested' 로 덮는다.
     ★ 막지 않고 조용히 되돌린다. 막으면 아이폰 손님은 아예 예약을 못 한다.
  2. guard_booking_distance : 좌표를 둘 다 알고 30km 초과면 거부,
     성(city_code)을 둘 다 알고 다르면 거부. 모르면 막지 않는다.
     거리 상한은 app_settings.booking.far_block_km 로 바꿀 수 있다(기본 30).

시험 — 603km 거부 / 하노이 마사지사 통과 / 손님이 confirmed 로 보내도 requested 로 저장.

문구도 갈랐다: STATUS_KO requested='신청 (수락 대기)', confirmed='예약 확정'.
화면 제목 '예약 완료'→'신청 완료', '예약이 확정되었습니다'→'신청을 보냈습니다',
'예약 확인'→'신청 확인', '내 예약'→'내 신청·예약'.

성사 안 된 2건은 삭제 (bookings_backup_20261015b 에 백업).

### 2026-10-16 — 전 구간 시험 통과 + 구멍 두 개 더 막음

실제 권한(authenticated)으로 손님·마사지사를 번갈아 흉내 내 끝까지 돌렸다. 7개 전부 통과 —
  1) 손님이 confirmed 로 보내도 requested 로 저장 (수수료율 0 = 창립 멤버)
  2) 손님 선톡 막힘
  3) Kun 수락 → confirmed + accepted_at 기록, 묶인 Thanh hà 건 자동 취소
  4) 늦은 수락 막힘
  5) 마사지사 선톡 후 손님 답장 통과
  6) 607km 신청 막힘

그 뒤 훑다가 구멍 두 개를 더 찾았다 —
  ★ 좌표 없이 주소를 직접 적으면 거리 검사를 **통째로 건너뛰었다.**
    다낭 마사지사가 하노이 신청을 받는 걸 확인했다. 좌표를 필수로 만들었다.
    (마사지사 길찾기에도 어차피 필요하다. 앱에서도 먼저 안내하게 했다.)
  ★ 알림이 아직 "새 예약이 들어왔습니다" 였다 → "새 신청이 들어왔습니다 — 수락해 주세요".
    취소 알림도 '신청' 으로 맞췄다.

남은 위험 — 프엉이 빈 마사지사 5명은 성 중심점으로 거리를 잰다. 호치민·칸호아는 성이 넓어
같은 성 안의 정상 신청도 30km 를 넘어 막힐 수 있다. 프엉을 받아야 한다 (안내는 보냈다).

## 2026-10-16 — 관리자 콘솔 전 표 쪽 나누기
가입자 명단에만 있던 쪽 나누기를 8개 표 전부에 넣었다.
베껴 쓰지 않고 공용 helper 로 뺐다 — 표마다 복사하면 한 곳 고칠 때 나머지를 빼먹는다.

- `pageOf(key, rows)` / `pageBar(key, p)` / `pageReset(key)` + `PAGE_DRAW` 등록표.
- 쪽 넘김·개수 바꾸기는 문서에 한 번 건 위임 리스너가 처리한다 (표가 다시 그려져도 살아 있다).
- 적용: members · roster · rep · bk · price · fraud · cp · traffic.
- 가입자 명단의 `MPAGE`/`#mper`/`#mpage` 전용 코드는 지우고 공용 helper 로 옮겼다.
  툴바의 '10명씩' 고르개도 뺐다 — 쪽 막대 안에 들어 있어 두 개가 되기 때문이다.
- 거르개·찾기·정렬을 바꾸면 1쪽으로 돌아간다 (`pageReset`). 3쪽에서 거르면 빈 화면이 뜬다.
- 줄이 10건 이하면 막대를 아예 안 그린다. 군더더기만 된다.

검증 (massaviet.com/admin, 2026-10-16)
- 막대 3개 떴다 — 유입 14건, 마사지사 12명, 가입자 59명. 나머지 표는 10건 이하라 안 뜬 게 맞다.
- 가입자 다음 ›  2/6 → 3/6, 50개씩 → 1/2쪽 1–50번째, 이름 찾기 거르니 1쪽으로 복귀.
- 마사지사 다음 ›  2/2쪽 11–12번째 — 표끼리 쪽이 섞이지 않는다.
- 콘솔 오류 0건.

## 2026-10-16 — iOS 1.0.15 심사 제출
- Codemagic 빌드 #33 은 '실패'로 보였지만 빌드·업로드·App Store Connect 처리는 전부 성공했다.
  실패한 건 마지막 'TestFlight 베타 심사 제출' 단계 하나뿐이고, 사유는 Complete test information is required
  — 외부 베타 테스트 정보가 비어 있어서다. 앱 심사와는 무관하다.
  ★ Codemagic 의 'post-processing failed' 를 빌드 실패로 읽지 말 것. 어느 단계가 실패했는지 봐야 한다.
- 1.0.15 버전 생성 → 빌드 33 첨부 → 한국어·베트남어 '업그레이드된 사항' 작성 → 심사에 추가 → 심사를 위해 제출.
- 출시 방식은 '자동으로 버전 출시' 로 되어 있다 (1.0.14 때 바꿔 둔 설정이 유지됨).
- 상태: 1.0.15 심사 대기 중. 최대 48시간.
- Apple Developer Program 사용권 계약 동의 완료 (2026-10-16, 사용자가 직접). 배너 사라졌고 무료 앱 계약도 갱신됐다.
  단, '유료 앱 계약' 은 새 버전이 따로 나와 있다 — 비즈니스 › 계약 › 약관 보기 및 동의하기.
  현재 계약이 2027-08-14 까지 활성 상태라 급하진 않지만, 수익 배분 계약이라 사용자가 직접 동의해야 한다.

## 2026-10-16 — #59 #60 #62 확인한 것

### Vercel (#62) — 메모 정정
- 이전 메모에 "Vercel 이 배포되든 말든 상관없어졌다"고 썼는데 정확하지 않다.
  massa-seven.vercel.app 은 **프록시 preview 배포**(dpl_B77SjUPU…, CLI 로 올림)에 붙어 있고,
  이게 app.massaviet.com 으로 넘겨주므로 **현재 앱이 정상 서빙된다** (지금 받기·신청 확인 문구로 확인).
- 다만 **git 자동배포는 죽어 있다.** 마지막 git 배포가 2026-09-21 이고, main 에 push 해도 새 배포가 안 뜬다.
  그래서 vercel.json 을 301 로 고쳐 push 해도 반영되지 않는다 — 배포를 따로 올려야 한다.
- ★ 내가 한때 "옛 앱(봇 포함)이 서빙되고 있다"고 잘못 판단했다. 'massa bot' 은 지금 앱에도 있는
  상담 탭 이름이고, 지워진 건 chatAutoReply 자동응답이다. 문자열만 보고 단정하지 말 것.
- 안드로이드 방문: 최근 30일 **0건** (ios 206 · web 88). Vercel 에 매달린 사용자는 없다.
- 사장님 결정: **301 리디렉트로 전환**. Vercel 로그인 필요.

### 네이버 서치어드바이저 (#59) — 자동화 불가 (재확인)
- searchadvisor.naver.com 은 브라우저 도구의 안전 제한으로 차단된다. 이전과 동일.

### 다음 검색등록 (#59) — 폼까지는 들어간다
- register.search.daum.net 접속 OK. https://massaviet.com 입력 → 신규등록 폼 통과.
- 막히는 지점: 다음/카카오 **로그인**과 [필수] 개인정보·서비스이용 **동의 체크** 두 개. 법적 동의라 사장님이 직접.

### 애드센스 (#60) — 보류 결정
- 사장님 결정: 보류. 이유 — 회사 소개형 10여 페이지라 저품질 반려 가능성이 크고,
  예약 0건인 지금 프리미엄 예약 서비스 사이트에 광고를 붙이면 신뢰도·전환에 역효과.

### Vercel git 연결이 안 되는 진짜 이유 (2026-10-16)
Vercel 계정 karmadc070-1667 의 '로그인 방법'에 붙은 **GitHub 신원은 박동춘-77 하나뿐**이다.
massa 저장소는 **karmadc070-droid** 소유라 Vercel 저장소 목록·검색에 아예 안 뜬다
("massa"를 검색한 결과, 박동춘-77 검색 결과가 없습니다).
GitHub 쪽은 문제없다 — Vercel 앱이 karmadc070-droid 에 '모든 저장소' 권한으로 설치돼 있다.
필요한 건 Vercel 에 karmadc070-droid 스코프를 **추가**하는 것뿐인데,
그 버튼을 누르면 뜨는 GitHub 인증 창을 다른 확장이 가로채서 브라우저 도구로는 못 끝낸다.

★ 판단: 여기에 더 매달릴 값어치가 없다. 301 전환의 유일한 이득은 Vercel 을 데이터 경로에서
빼는 것인데, 지금 프록시가 멀쩡히 돌고 안드로이드 사용자는 0명이다.
#62 를 **진짜로** 끝내려면 git 을 고칠 게 아니라 **Vercel 프로젝트를 삭제**하면 된다 (클릭 한 번, git 불필요).

### #62 종료 처리 (2026-10-16)
사장님 결정: '프록시로 충분' 으로 닫는다.
- vercel.json 을 301 로 고쳤던 것을 **프록시(dest)로 되돌렸다** — 어차피 배포가 안 되므로
  저장소 파일이 실제 배포본과 달라 다음 사람이 헷갈릴 이유를 없앴다.
- .vercelignore 머리말에 "이 파일을 고쳐도 배포되지 않는다"를 적어 뒀다.
- 남은 상태: 앱 = VPS, Vercel = 옛 주소용 프록시. 의존 사용자 0명.

## 2026-10-17 — #59 네이버·다음 검색 등록

### 네이버 서치어드바이저 — 완료
- 소유확인은 **사이트에 심어야** 통과한다. 두 방식 다 깔았다 (어느 쪽을 보든 통과하도록).
  · `site-src/build.py` 의 `verify` 에 `naver-site-verification` 메타 추가
    — **루트(ko/index)에만** 넣는다. 네이버는 거기만 본다. vi·en 에는 안 들어간다.
  · 확인 파일 `site/naver107fcbfe0e4530f07911cbc3e3f54337.html` 도 build.py 가 생성한다.
    내용은 **파일 이름(확장자 제외)** 이어야 한다.
- 사이트맵 제출칸은 도메인이 **안 붙어 있다**. 전체 URL 을 넣어야 한다
  (`sitemap.xml` 만 넣으면 "올바른 URL 형식으로 입력해주세요").
  ★ 내가 "도메인이 이미 붙어 있다"고 잘못 안내해서 사장님이 `http://sitemap.xml` 을
    사이트로 잘못 등록했다가 지웠다. 화면을 못 보는 안내는 단정하지 말 것.
- ★ searchadvisor.naver.com 은 브라우저 도구가 도메인째 차단한다. 로그인과 무관하다.
  앞으로도 네이버 콘솔 조작은 사장님 몫이다. 내가 할 수 있는 건 사이트에 파일·태그를 심는 것까지.

### 다음 검색등록 — 신청 제출
- 제목 massa 마싸 / URL https://massaviet.com / 지역 "베트남 전지역"
- 디렉토리: 생활,건강>패션,미용>피부관리 (목록에 '마사지'가 없다. 다음이 검토 때 바꿀 수 있다고 안내)
- 신청자: MOAPKJG · karmadc070@gmail.com
- 거절 사유에 "콘텐츠의 양이 충분치 못함" 이 명시돼 있다. 반려 가능성 있음 — 재신청 가능.
- 기술 메모 두 가지
  · 디렉토리 고르개는 `daum.popup()` 팝업이라 탭 그룹 밖으로 나간다. 같은 URL 을 새 탭으로 열어
    radio 값(`16455¶...`)을 보고 부모 폼의 `dir_seq`·`dir_path` 를 직접 채웠다.
  · 이 사이트는 CDP 클릭·JS 평가가 자주 timeout 난다. 입력은 JS 로, 최종 클릭은 사장님이 했다.
  · computer.type 이 한글을 깨뜨린다(홈뷰티→홈뻐티, 왁싱→왕싱). 한글은 네이티브 setter + input 이벤트로 넣을 것.

## 2026-10-18 — ★ 알림이 아무에게도 안 가고 있었다 (예약 0건의 직접 원인)

마사지사 알림 경로를 처음부터 끝까지 따라가 본 결과.

| 경로 | 상태 |
|---|---|
| 문자(SMS) | **아예 없다.** functions/·scripts/ 어디에도 SMS 발송 코드가 없다 |
| 아이폰 푸시 | 구현돼 있으나 **등록된 토큰 0건** |
| 안드로이드 푸시 | **구현 자체가 없다** |
| 앱 내 알림함 | 작동 (notifications 테이블) |

근거
- `push_tokens` 전체 **0행**. 마사지사 12명 중 누구도 기기 등록을 한 적이 없다.
- `notifications` 26행 전부 `pushed_at` 이 찍혀 있다. send-push 가 `claim_unpushed_notifications` 로
  **먼저 '보냄' 표시를 하고** 그 다음 토큰을 찾기 때문이다. 토큰이 없으면 조용히 아무 데도 안 가고
  기록만 '보냄'으로 남는다. → 대시보드·DB 만 보면 잘 나간 것처럼 보인다. 속으면 안 된다.
- index.html `setupPush()` 첫 줄: `if (!SESSION || !N || N.platform !== 'ios') return;`
  안드로이드는 `window.MassaNative` 자체가 없고(TWA), `sw.js` 에 `push` 이벤트 핸들러도 없다.

의미
- 손님이 신청해도 마사지사는 **앱을 직접 열어 보기 전까지 모른다.**
- 지난번 "마사지사들이 주문 온 줄 몰랐다"를 마사봇 탓으로만 정리했는데 그건 일부였다.
  근본 원인은 이것이다. 예약 0건과 직접 연결된다.

할 일 (우선순위 순)
1. 마사지사 알림은 **문자가 맞다.** 푸시는 앱 깔고 권한 준 사람에게만 가는데,
   현지 마사지사에게 그걸 기대할 수 없다. SMS 업체 계약이 전화 OTP(#84)와 같은 선행조건이다.
2. 안드로이드 푸시 — TWA 라 웹푸시(FCM + sw.js push 핸들러)를 붙여야 한다. 지금은 0.
3. send-push 가 '토큰 없음'을 성공으로 기록하지 않게 고칠 것. 안 보낸 건 안 보냈다고 남겨야 한다.

## 2026-10-18 — Glow 는 마사지사에게 '전화'를 건다 (문자도 푸시도 아니다)

Glow 공식 블로그에서 결정적인 문서를 찾았다.
「Hướng dẫn xác thực thuê bao di động (SIM chính chủ) dành cho kỹ thuật viên Glow」
(기술자용 SIM 본인명의 인증 안내 · v1 · 2026-08-05 시행 · Glow Vietnam 운영팀 발행)
https://glowvietnam.com/vi/blog/huong-dan-xac-thuc-thue-bao-di-dong-sim-chinh-chu-danh-cho-ky-thuat-vien-glow-64

원문 핵심:
  "기술자가 고객이 예약하거나 기술자를 선택했을 때 **알림 전화(cuộc gọi thông báo)** 를
   항상 받을 수 있도록, Glow 는 모든 기술자에게 본인명의 SIM 인증을 권장합니다."
목적으로 적힌 세 가지도 전부 통화 기준이다.
  · 주문 알림 **전화**를 정상적으로 받을 수 있게
  · 주문을 빨리 받을 가능성을 높이려고
  · 고객·Glow 시스템과 연락이 끊기지 않게
본인명의가 아닌 번호를 쓰는 기술자는 앱 지원센터로 연락해 번호를 바꾸라고 안내한다.

→ **Glow 의 1차 알림 수단은 전화다.** 문자가 아니다. 푸시도 아니다.
   전화는 앱을 안 깔아도, 화면이 꺼져 있어도, 권한을 안 줘도 닿는다. 놓치기가 어렵다.
   베트남은 미등록 SIM 규제·스팸 차단이 있어서 본인명의 인증까지 요구하는 것이다.

부수 확인
- Glow 는 고객용·기술자용이 **한 앱**이다 (Play 리뷰에 기술자가 직접 "both for technicians
  and customers" 라고 썼고 Glow 가 프로필·가용시간 안내로 답글을 달았다).
- 법인: Orderdi Joint Stock Company / Công ty Cổ Phần Công nghệ BK Việt Nam, 하노이 Trần Duy Hưng 170.
  Play 100K+ 다운로드, 4.7점 (리뷰 2.7K).
- Zalo OA 를 쓴다 (사이트에 zalo-platform-site-verification 메타 + Zalo·Messenger·WhatsApp 버튼).
  다만 **주문 알림에 Zalo ZNS 를 쓴다는 증거는 못 찾았다** — 추측하지 말 것.
- 이 문서가 2026-08 에 v1 로 나왔다는 건 Glow 도 알림 전달 문제를 겪고 손을 봤다는 뜻이다.

★ APK 디컴파일은 하지 않았다. 공개 자료(Play 등록정보·Data safety·공식 블로그)만 썼다.

massa 에 주는 결론
  알림 수단 우선순위를 **전화 > 문자 > 푸시** 로 본다. 지금 massa 는 푸시 하나뿐이고
  그나마 토큰 0건이라 사실상 아무것도 없다. 경쟁사가 전화까지 쓰는 이유가 분명하다.

## 2026-10-18 — 알림이 실제로 닿게 만들기 (계획)

### 왜 푸시인가
베트남 법인이 없다. 문자·음성은 브랜드네임 등록이 필요하고 승인에 2~6개월 걸리며
사업자등록증을 요구한다. **푸시(APNs·FCM)는 베트남 사업자가 필요 없고 무료다.**
법인이 없는 지금 massa 가 쓸 수 있는 유일한 자동 알림이다.

### 안드로이드를 어떻게 할 것인가 — Firebase 없이 간다
안드로이드 앱은 TWA(웹 껍데기)다. 네이티브 FCM SDK 를 넣을 수 없다.
대신 **표준 Web Push + VAPID** 를 쓴다. 브라우저가 주는 endpoint 로 그냥 POST 하면 되고
Firebase 콘솔도 프로젝트도 필요 없다. 키 한 쌍만 만들면 된다.

★ 페이로드는 **비워서** 보낸다. Web Push 본문 암호화(aes128gcm)를 구현하지 않기 위해서다.
  서비스워커가 빈 push 를 받으면 "새 신청이 들어왔습니다" 고정 문구로 알림을 띄우고,
  누르면 앱이 열린다. 마사지사에게 필요한 건 '뭔가 왔다'는 사실이지 본문이 아니다.
  암호화를 넣으려다 세 배 복잡해지는 것보다 이쪽이 낫다.

### 순서 (사장님 승인받은 순서)
1. 안드로이드 웹푸시 추가 (VAPID + sw.js) → 검증: 안드로이드 기기에 알림 도착
2. iOS 푸시 토큰 등록 점검           → 검증: 사장님 폰 토큰이 push_tokens 에 생김
3. '토큰 없음'을 성공으로 기록하는 버그 수정 → 검증: 토큰 없으면 미발송으로 남음
4. 채팅 연락처 차단 (서버에서 번호 패턴 거부) → 검증: 번호 넣은 메시지 거부
5. 주소는 수락 후에만 노출            → 검증: requested 상태에서 주소 안 보임

### 유출(이탈) 관련 현황 — 확인한 사실
- `profiles` RLS 는 self + admin 만 SELECT. **마사지사는 손님 이름·전화를 못 읽는다.**
- `bookings` 에 전화번호 칼럼 자체가 없다. 파트너 화면은 주소·호실·시간만 보여준다.
- 남은 누수는 두 개뿐: ① 채팅 본문에 번호를 적는 것 ② 현장 대면. ①만 막을 수 있다 (4번 항목).
- 앱 내 채팅은 **이미 있다** (마사지사 선발신 강제). 새로 만들 필요 없다.

### 진행 결과 (2026-10-18)
- N1 안드로이드 웹푸시: sw.js push/notificationclick 핸들러 + index.html setupWebPush() +
  send-push 에 sendWebPush() 추가. VAPID 키를 .env 와 docker-compose(functions) 에 넣고 재기동.
  배포본 확인: app.massaviet.com/sw.js 에 push 핸들러 있음, 컨테이너에 VAPID 3개 들어감.
- N3 '안 보냈는데 보냄' 버그: notifications.push_result 추가. 받을 기기가 없으면 'no_device' 로 남긴다.
  검증: 테스트 알림 1건 → push_result='no_device'. 예전처럼 조용히 '발송'으로 남지 않는다.
- N4 채팅 연락처 차단: guard_no_contact_in_message 트리거. 12가지 문장으로 검증 12/12 통과
  (번호·zalo·wa.me 는 차단, 가격 300.000 VND·시간 14:30·호실 1203 은 통과).
  ★ 숫자만 뽑아 붙이는 방식은 버렸다 — 무관한 숫자가 이어 붙어 멀쩡한 대화를 막는다.
- N5 주소 수락 후 노출: **화면만 고쳤다. 아직 진짜 막은 게 아니다.**
  `bookings_provider_read` RLS 가 행 전체를 허용해서 REST 로 주소를 그냥 읽을 수 있다.
  제대로 막으려면 마스킹하는 SECURITY DEFINER 읽기 경로로 바꾸고 직접 SELECT 를 걷어내야 한다.
  ★ 화면에만 둔 규칙은 규칙이 아니다 — 이번 세션에서 이미 두 번 겪었다. 미완으로 남긴다.

### 함정 두 개 (다음에 또 걸린다)
1. PowerShell 에서 SQL 을 base64 로 넘기면 `$fn$` 달러 인용이 깨진다. 함수 본문이 통째로
   SQL 로 파싱돼 "syntax error at or near if" 가 난다. **SQL 파일은 scp 로 올릴 것.**
2. PowerShell here-string `@"..."@` 는 `$` 를 확장한다. 정규식의 `$` 가 사라져 테스트가
   거짓 통과했다. 변수 확장이 필요 없으면 `@'...'@` 를 쓸 것.

## 2026-10-18 — 알림 소리·배너, 그리고 '알림 강제'

### 웹푸시 검증 완료 (폰에 실제로 떴다)
구독 → FCM → 전송 → push_result='sent' → 폰 알림 표시까지 전 구간 확인.
가는 길에 잡은 버그 두 개
  · `push_tokens` 의 `CHECK (platform = 'ios')` 가 web 토큰을 거부. ('ios','web') 으로 고침.
  · 앱이 그 오류를 `.then(ok, fail)` 로 삼켜서 화면에 아무 표시가 없었다.
    → '구독은 됐는데 토큰 0건'이면 앱이 아니라 저장 쪽을 먼저 본다.

### 소리·헤드업 배너는 웹푸시로 불가능 (확인함)
안드로이드는 **알림 채널**이 소리·중요도를 정하고, 크롬은 origin 마다 채널을 하나 만든다.
웹페이지는 그 채널의 중요도를 바꿀 수 없고, 채널은 한 번 생기면 중요도가 고정된다.
웹에서 되는 건 `vibrate` 뿐 — 넣었다.
→ 소리 + 헤드업을 코드로 지정하려면 **네이티브 앱**이어야 한다. 지금 안드로이드는 TWA 다.

### ★ '알림 허용 강제'는 OS 차원에서 불가능하다
안드로이드 13+ / iOS 모두 런타임 권한이고 사용자가 거부할 수 있다. 우회 수단은 없다.
대신 **제품 규칙으로 강제**한다 — 효과는 같다.
  · 알림이 꺼진 마사지사는 **영업 ON 으로 바꿀 수 없다**
  · 따라서 손님 목록에도 안 뜬다 → 주문을 받으려면 알림을 켤 수밖에 없다
  ★ 반드시 **서버에서** 막는다. KYC 잠금(guard_provider_kyc)과 같은 방식.

### N8·N9 완료 (2026-10-18)
- N8 서버 잠금: `guard_provider_push` — 등록된 기기가 없으면 is_active 를 켤 수 없다.
  끄는 것은 항상 허용한다(이미 켜진 사람을 가두면 빠져나올 길이 없다).
  시험: 끄기 통과 / 켜기 거부 확인.
  ★ 기존 12명은 전원 is_active=true 인데 토큰 0건이다. 소급 적용은 안 되지만
    **한 번 끄면 알림을 켜기 전까지 다시 못 켠다.** 그래서 12명에게 미리 안내를 보냈다(N11).
- N9 권한 요청을 버튼으로: 로드 중 `requestPermission()` 은 크롬이 막는다(사용자 조작 없음).
  실제로 그래서 권한 창이 안 떴고 토큰이 0건이었다.
  이제 · 이미 허용 → 조용히 구독 갱신 · 아직이면 → 하단 배너, 버튼 누를 때 요청.
  거부 상태면 자물쇠 아이콘으로 바꾸라고 안내한다.

## 2026-10-18 — 안드로이드 네이티브 전환 (N10) 작업분

TWA → Capacitor 네이티브. **이유는 하나뿐이다** — 웹푸시는 소리·헤드업 배너를 못 낸다.
안드로이드는 알림 채널이 그걸 정하는데 웹페이지가 채널 중요도를 건드릴 수 없다.

### 한 것
- `capacitor/package.json` 에 `@capacitor/android` 추가
- `native.js registerPush()` 에 **채널 생성** 추가 — id `massa_booking`, importance 5(긴급),
  visibility 1, vibration. 안드로이드일 때만 만든다.
  ★ 채널은 한 번 만들어지면 설정이 고정된다. 바꾸려면 id 를 올려야 한다 (massa_booking_v2 …).
- `index.html setupPush()` — 네이티브면 platform(ios/android)을 그대로 쓰고, 아니면 웹푸시.
- `push_tokens` 제약에 'android' 추가 (ios·web·android).
- `send-push` 에 **FCM HTTP v1** 발송 추가. 레거시 서버키는 폐지돼서 **서비스 계정으로
  OAuth2 토큰**을 받아야 한다 (RS256 JWT → oauth2.googleapis.com/token, 50분 캐시).
  메시지에 `android.notification.channel_id = massa_booking` 을 실어야 그 채널이 쓰인다.
- `codemagic.yaml` 에 `android-play` 워크플로 추가. versionCode 는 100+빌드번호
  (기존 TWA 가 3이라 충돌 없음).

### 함정 (또 걸린다)
★ codemagic.yaml 안에 파이썬을 인라인으로 넣지 말 것. 여러 줄 문자열의 들여쓰기가
  YAML 블록 스칼라를 끊어서 파일 전체가 깨진다. → `scripts/android-gradle-patch.py` 로 뺐다.

### 남은 것 (사장님 입력 필요)
1. **FCM 서비스 계정 키** — Firebase 콘솔 → 프로젝트 설정 → 서비스 계정 →
   '새 비공개 키 생성' → JSON. 이걸 VPS `.env` 의 `FCM_SERVICE_ACCOUNT` 에 한 줄로 넣어야
   안드로이드로 푸시가 나간다. (docker-compose·함수는 이미 준비됨)
2. **Codemagic 환경변수 그룹 `android_signing`** — KEYSTORE_PASSWORD · KEY_ALIAS · KEY_PASSWORD
   (값은 android-package/signing-key-info.txt 에 있다)

### 메모 정정
서명키가 공개 저장소에 올라가 있다고 경고했는데 **틀렸다**. `.gitignore` 에 이미
`android-package/` · `*.keystore` · `signing-key-info.txt` 가 있고 git 추적 대상이 아니다.
로컬 폴더에 파일이 보인다고 저장소에 있다고 단정했다. `git ls-files` 로 먼저 확인할 것.
Play 앱 서명은 켜져 있다(진짜 키는 구글 보관, 로컬은 업로드 키).

### FCM 서버 연동 완료 (2026-10-18)
- 서비스 계정 키를 VPS `.env` 의 `FCM_SERVICE_ACCOUNT` 에 **한 줄 JSON**으로 넣었다.
  저장소에는 없다 — `.gitignore` 에 `*firebase-adminsdk*.json` 추가함.
- ★ 함정: PowerShell `Set-Content -Encoding UTF8` 이 **BOM** 을 붙인다. .env 에 그대로 들어가
  JSON.parse 가 깨진다. 서버에서 `FCM_SERVICE_ACCOUNT='\xef\xbb\xbf` 를 잘라냈다.
  다음엔 `-Encoding utf8NoBOM` 을 쓰거나 서버에서 거를 것.
- 검증: 가짜 토큰으로 실제 FCM 엔드포인트 호출 →
  OAuth 토큰 발급 성공, FCM 이 400 INVALID_ARGUMENT("not a valid FCM registration token").
  **인증·권한·프로젝트 연결 정상.** 진짜 기기 토큰만 있으면 바로 간다.
- 참고: `push_tokens.token` 에 형식 검사(check)가 있어서 아무 문자열이나 못 넣는다.
  가짜 토큰으로 end-to-end 시험이 안 되니, FCM 경로는 위처럼 직접 호출로 확인할 것.

## 2026-10-18 안드로이드 서명 — 저장소에 없는 키스토어를 가리키고 있었다
- `codemagic.yaml` 의 android-play 가 `$CM_BUILD_DIR/android-package/signing.keystore` 를 참조했는데
  `android-package/` 는 `.gitignore:9` 로 통째로 제외돼 있다. CI 체크아웃에는 그 파일이 없다.
  빌드를 돌렸으면 gradle 서명 단계에서 죽었을 것이다. 돌리기 전에 발견했다.
- 고친 방법 — Codemagic 의 Code signing identities(Android keystores)에 키스토어를 올리고
  `environment.android_signing: [massa_upload_key]` 로 참조한다.
  Codemagic 이 CM_KEYSTORE_PATH · CM_KEYSTORE_PASSWORD · CM_KEY_ALIAS · CM_KEY_PASSWORD 를 넣어 준다.
  환경변수 그룹 `android_signing` 은 필요 없어졌다 (만들지 말 것).
- 교훈 — 빌드 스크립트가 참조하는 경로는 `git ls-files` / `git check-ignore` 로 실재를 확인한다.
  로컬에 파일이 있다는 것은 CI 에 있다는 뜻이 아니다. (저장소 공개/비공개 오판과 같은 뿌리의 실수다.)

## 2026-10-18 저장소 비공개 전환 → Codemagic 접근 끊김 → 공개로 복귀
- 비공개로 바꾼 순간 `git ls-remote` 가 "Invalid username or token" 으로 실패했다.
  연결 방식이 GitHub 연동이 아니라 **Other**(인증 없는 공개 URL)였기 때문이다.
- Codemagic 에 연결된 GitHub 계정은 parkdongchun-77, 저장소 주인은 karmadc070-droid 로 서로 달라
  저장소 목록이 비어 있었다. GitHub 연동으로 갈아타려면 계정 정리가 필요하다.
- 애초에 비공개로 바꾼 이유(내가 "서명 키가 공개 저장소에 있다"고 한 것)는 오판이었다.
  keystore · FCM 키 · .env 모두 추적된 적 없다. 사용자 판단으로 공개로 되돌렸다.

## 2026-10-18 안드로이드 빌드를 macOS 로 옮기면서 생긴 함정 세 가지
1. `linux_x2` 는 현재 Codemagic 요금제에서 막혀 있다 → `mac_mini_m2` 로 바꿨다 (iOS 가 이미 쓰고 있어 검증됨).
2. **`sed -i` 를 macOS 에서 쓰면 안 된다.** BSD sed 는 `-i` 뒤에 백업 확장자를 요구해서
   치환식이 확장자로, 파일명이 스크립트로 해석된다. 실제 오류는 `sed: ww/index.html: No such file or directory`
   (`www` 의 첫 `w` 가 sed 의 쓰기 명령으로 먹혔다). → `perl -pi -e` 로 교체. 리눅스·macOS 둘 다 돈다.
   세 군데였다 (index.html 주입 1, versionCode·versionName 2). 하나만 고쳤으면 다음 단계에서 또 죽었다.
3. artifact 경로는 **working_directory 기준**이다. `capacitor/android/...` 로 적었더니 하나도 안 잡혔다.
   → `android/app/build/outputs/**/*.aab|apk`.

그리고 AAB 는 폰에 직접 설치할 수 없다. 소리·배너를 실제로 확인하려면 APK 가 필요해서
`bundleRelease assembleRelease` 로 둘 다 만든다.

주의 — 이 APK 는 업로드 키로 서명돼 있고, Play 에서 받은 기존 앱은 구글 키로 서명돼 있다.
패키지(app.massa.hanoi)가 같아서 **기존 앱을 지우고 설치해야 한다** (서명 불일치로 덮어쓰기 거부).

## 2026-10-18 server.url 로 '웹 즉시 반영'을 유지하려던 안 — 폐기
한 번 권장했다가 확인 후 철회했다. 근거 두 가지.
- Capacitor 공식 설정 문서: `server.url` = "External URL for the Web View (**live-reload; not for production**)".
- `android` 플랫폼별 override 표에 `server` 키가 **없다**. 안드로이드만 따로 못 준다 →
  설정하면 이미 심사 통과한 iOS 에도 적용된다.
- 덧붙여 원격 URL 만 띄우는 껍데기는 Play '최소 기능/웹뷰 래퍼' 정책의 전형적 사례다.
  TWA 는 구글이 공식 허용하는 형식이라 괜찮았지만 Capacitor 껍데기는 그 보호를 못 받는다.
교훈 — 설정 옵션을 권장하기 전에 공식 레퍼런스에서 (1) 운영 지원 여부 (2) 적용 범위를 먼저 본다.

## 2026-10-18 안드로이드 1.1.101 프로덕션 제출
- 내장 www 방식으로 확정. 이제 **웹만 고쳐서는 안드로이드에 반영되지 않는다** — iOS 와 같은 리듬이 됐다.
  앞으로 index.html 등을 고치면 android-play 빌드·출시를 같이 돌려야 한다.
- Play 기존 최고 versionCode 는 3 이었다. 새 빌드는 101 (CM_BUILD_NUMBER 기반 100+1).
- 검토 경고 2개는 선택 사항(난독화 매핑 파일·디버그 심볼 없음). 오류 없음. 지원 기기 변동 없음.
- 기존 TWA 사용자는 Play 업데이트로 자동 교체된다 (Play 앱 서명 키가 같으므로 서명 문제 없음).
  단 **Codemagic 이 만든 APK 를 직접 설치할 때는** 업로드 키 서명이라 기존 앱을 지워야 한다.

## 2026-10-18 ★ 마사지사 12명 중 알림 켠 사람 0명 — 진짜 원인은 번역 누락이었다
증상 — 승인 마사지사 12명, push_tokens 보유 0명(사장님 테스트 계정 2개만), 예약 0건.
앱 내 안내 12건은 전부 `push_result=no_device`, `is_read=0`. "알림을 켜라"를 알림으로 보낸 순환 실패.

**직접 원인** — `showPushBanner()` 의 두 문구가 DICT 에 없었다.
  '알림을 켜야 새 신청을 받을 수 있습니다.' / '알림 켜기'
`trOne` 은 사전에 없으면 한국어를 그대로 돌려준다(`if (!e) return ko`).
→ 베트남 마사지사들은 화면 아래에 **읽을 수 없는 한국어 띠**를 봤다. 안 켠 게 아니라 뭔지 몰랐다.
교훈 — 동적으로 만드는 문자열은 DICT 등록을 같이 해야 한다. 파일 내 등장 횟수 1회 = 사전 미등록 신호.

**고친 것**
- DICT 에 알림 관련 6개 문구 추가 (vi·en·zh·ja). 실제로 trOne 돌려 6/6 번역 확인.
- 마사지사(`application_status='approved'`)에게는 얇은 띠 대신 **전체 화면**으로 막는다 (`showPushGate`).
  권한이 'denied' 면 앱 안에서 되돌릴 수 없으므로 안내 + 닫기만 준다 — 안 그러면 앱을 못 쓴다.
- 네이티브에서 거절한 경우에도 같은 화면의 denied 모드를 띄운다.
- 배포본(app.massaviet.com)에서 베트남어 문구·pushGate·isApprovedProvider 존재 확인.

**타이밍이 유리했다** — 안드로이드는 아직 TWA(웹 로드)라 스토어 출시 없이 즉시 반영됐다.
네이티브(1.1.101)가 배포되면 이 경로가 사라지므로, 앞으로 웹 수정은 android-play 빌드도 같이 돌려야 한다.

**부수 수정**
- auth.users / auth.identities 의 `@gmail.con` → `@gmail.com` (Mins). 메일 정상 도착으로 오타 확정.
- 이메일 11건 발송 (Resend, massa@moahagwon.com) → 10 delivered / 1 sent, 반송 0.

## 2026-10-18 배포 스크립트가 저장소 이름 변경으로 깨졌다
`vps-deploy-app.sh` 가 `$TMP/massa-main` 을 박아 두고 있었는데 저장소가 karmadc070-droid-massa 로
바뀌어 압축 안 폴더명도 바뀌었다. → `find -maxdepth 1 -type d | head -1` 로 찾아 쓰도록 수정.
그리고 **PowerShell 파이프로 셸 스크립트를 보내면 한글이 깨져** 문법 오류가 난다(따옴표가 깨진다).
반드시 scp 로 파일 그대로 보낸다 — .sql 때와 같은 함정이다.

## 2026-10-18 수락할 때까지 반복해서 울리기 (30초 간격 · 최대 10회)
사장님이 실제 테스트에서 "소리가 한 번만 난다 — 못 들으면 놓친다"를 짚어 주셔서 만든 것.

구조 — sw.js 가 이미 `tag:'massa-booking'` + `renotify:true` 라서
같은 알림을 다시 보내면 **쌓이지 않고 덮어쓰면서 소리를 다시 낸다.** 서버가 반복만 하면 된다.
- `notifications` 에 `push_tries`, `next_push_at` 추가.
- `claim_unpushed_notifications()` 가 (a) 미발송 + (b) 반복 차례가 된 booking_new 를 함께 집는다.
- 멈춤: is_read=true / 예약이 requested 를 벗어남 / 10회 / 생성 후 10분. booking_new 만 반복한다.
- 크론 최소 주기가 1분이라 massa_push.sh 가 `call; sleep 30; call` 로 30초 간격을 만든다.
검증 — tries 1→4 증가 확인, 읽음 처리 후 멈춤 확인. 둘 다 눈으로 봤다.

### ★ 오늘 같은 뿌리로 세 번 깨졌다 — PowerShell 로 셸 명령을 보내지 말 것
1. heredoc 으로 보냈더니 `$(...)`·`$S` 가 **로컬에서 전개**돼 스크립트가 깨지고
   NOTIFY_SECRET 이 파일에 박히고 작업 화면에 노출됐다 → 시크릿 회전함.
2. `tr -d "\r"` 로 CR 을 지우려 했는데 PowerShell 이 `\r` 을 **`r`** 로 넘겨
   알파벳 r 이 전부 지워졌다 (grep→gep, curl→cul, /root→/oot, /var→/va).
   크론은 돌지만 스크립트가 종료코드 1 로 죽어 푸시가 멈췄다.
3. 그 검증으로 `grep -c NOTIFY_SECRET` 과 `sleep 30` 을 썼는데 **둘 다 r 이 없어서** 통과해 버렸다.
   → 검증 문자열은 깨질 수 있는 문자를 포함해야 한다. scp 로 보내고 파일로 검증한다.

### 시크릿 회전에서 또 하나
`docker compose restart` 로는 .env 가 다시 읽히지 않는다. `up -d --force-recreate` 여야 한다.
그리고 "틀린 시크릿으로 401" 은 검증이 아니다 — 옛 값이든 새 값이든 틀리면 401 이라 구분이 안 된다.
**올바른 검증은 '.env 의 현재 값으로 호출했을 때 200'** 이다.

### PostgREST 스키마 캐시
테이블에 컬럼을 추가하면 rest 컨테이너가 모른다. `scripts/vps-reload-schema.sh` 를 돌려야
RPC 가 새 컬럼을 포함해 동작한다. 함수는 psql 로는 되는데 API 로는 안 되면 이걸 의심한다.

## 2026-10-18 기기가 생길 때까지 기다리는 알림
문제 — 마사지사 11명이 기기 0대라 지금 공지를 보내면 전부 `no_device` 로 영구 실패한다.
아침에 보낸 안내 12건이 실제로 그렇게 사라졌다.
해법 — `claim_unpushed_notifications()` 에 (c) 분기 추가.
  notice·info·approved 는 기기가 없으면 next_push_at 을 10분 뒤로 잡고, 기기가 생기면 그때 전달한다 (3일까지).
검증 (실제로 돌려 확인)
  A) 기기 있는 계정 → 한 번 전달, next_push_at null (대기 안 함) ✓
  B) (c) 분기 → 대기 시각 지나고 기기 있으면 집힘 ✓
  C) booking_new + 기기 없음 → **대기한다**. 처음엔 안 기다리게 하려 했는데 그대로 뒀다.
     예약 받은 직후 앱을 열어 알림을 켜면 5분 안에 그 예약이 도착하므로 오히려 낫다.
     주석을 실제 동작에 맞게 고쳤다 (코드와 설명이 어긋나면 다음 사람이 속는다).

함정 — `push_tokens.token` 에 `length >= 32` CHECK 가 있다. 가짜 토큰으로 테스트하려다 막혔다.
검증은 기기를 가진 실제 계정으로 해야 한다.

## 2026-10-18 어드민 글자 크기
본문 14.5→16px, 표 13→14.5px 등 읽는 면만 키웠다 (레이아웃 수치는 안 건드림).
좌측 '지표' 라벨은 일반 뱃지(.tag)의 테두리를 물려받는데 `padding:0 10px 22px` 가 겹쳐
속이 빈 큰 칸처럼 보였다. 15px + 글자에 맞는 여백으로 고쳤다.

## 2026-10-18 ★ 웹푸시가 모든 알림에 '새 신청이 들어왔습니다' 를 띄우고 있었다
사장님이 "환영 푸시가 안 왔다"고 해서 A/B 로 확인하다 두 가지가 같이 드러났다.

1) **tag 충돌** — 모든 알림이 `tag:'massa-booking'` 하나를 쓴다. 공지를 보내면 직전 예약 알림을
   덮어쓴다. A/B 에서 notice·booking_new 를 6초 간격으로 보냈더니 폰에 하나만 떴다.
2) **더 심각 — 문구가 거짓이었다.** 웹푸시는 본문을 안 싣기 때문에 sw.js 가 고정 문구를 띄우는데
   그게 'Có yêu cầu mới'(새 신청이 들어왔습니다) 였다. 환영 공지를 보내도 그렇게 떠서
   마사지사가 앱을 열면 예약이 없다. 11명에게 그대로 보냈으면 거짓 안내가 될 뻔했다.

조치 — 문구를 종류 중립으로 바꿨다: 'Bạn có thông báo mới — hãy mở ứng dụng để xem.'
(새 알림이 있습니다 — 앱에서 확인하세요). CACHE 를 massa-v3 로 올려야 새 워커가 적용된다.

하지 않기로 한 것 — 본문 암호화(RFC 8291). 구현하면 실제 문구와 종류별 tag 가 되지만,
1.1.101 네이티브가 며칠 뒤면 나오고 거기서는 본문이 그대로 실린다. 곧 안 쓸 경로에
동작 중인 발송기를 수정하는 건 수지가 안 맞는다고 판단했다. 네이티브 이후 재검토.

교훈 — 알림 문구는 '모든 종류에 대해 사실'이어야 한다. 한 종류를 기준으로 쓰면 나머지가 거짓말이 된다.

## 2026-10-18 iOS 점검 — 반복 발송이 아이폰에 알림을 쌓을 뻔했다
사장님이 "iOS 는 동일하게 적용됐나" 물어서 확인하다 발견.

반영됨 (서버라 플랫폼 무관) — 30초 반복 / 기기 대기 / 본문 전달(APNs 는 원래 본문을 싣는다)
반영 안 됨 (앱에 번들돼 있어 새 빌드 필요) — 베트남어 번역, 마사지사 전체 화면 잠금
  iOS 는 server.url 이 없어 index.html 을 빌드 시점에 앱 안에 넣는다. 웹 배포로는 안 바뀐다.

★ 놓쳤던 것 — `sendApns` 에 `apns-collapse-id` 가 없었다. 안드로이드 웹푸시는 `tag` 로
  한 줄을 덮어쓰는데 iOS 는 그 장치가 없어서, 30초×10회 반복이 **알림 10개로 쌓일** 상황이었다.
  FCM(안드로이드 네이티브)에도 `tag` 가 없어 같은 문제가 있었다. 둘 다 추가했다.
  collapse 키 — 예약은 `b-<booking_id>`, 그 외는 `k-<kind>` (APNs 는 64바이트 제한).
  교훈: 한 플랫폼에 기능을 넣으면 나머지 두 경로(APNs·FCM·WebPush)를 같이 본다.

### ★ Edge Function 의 실제 경로
`/root/massa/functions/` 가 아니라 **`/root/massa/volumes/functions/`** 다.
잘못된 경로에 scp 하고 "배포했다"고 넘어갈 뻔했다. 검증 스크립트가 파일을 못 찾아 드러났다.
배포 후에는 반드시 서버의 실제 파일에서 grep 으로 확인한다.

### 테스트 찌꺼기
ABTEST-BOOKING 을 안 지워서 크론이 매분 반복 발송하고 있었다(사장님 폰이 계속 울렸을 것).
테스트 알림은 만든 즉시 삭제까지 스크립트에 넣는다.

### 마사지 종류별 페이지 (2026-10-19)
모아학원처럼 검색에 걸릴 실제 공개 페이지를 늘리려고 종류별 소개 페이지를 만들었다. 문구는 site-src/massage_content.py, 어느 종류·몇 분 코스가 있는지는 **빌드할 때 DB(services, is_active, category=massage)에서** 읽는다.
그래서 build.py 는 이제 인터넷(api.massaviet.com)이 되는 곳에서 돌려야 하고, 못 읽으면 일부러 멈춘다(종류 페이지 없이 배포되는 것을 막으려고). 가격은 테라피스트마다 달라 페이지에 넣지 않았다 — 금액이 바뀌어도 페이지가 틀려지지 않는다.
VIBI·KBizV 처럼 VPS cron 으로 돌리지 않은 이유: 이 사이트는 GitHub → vps-deploy-massaviet.sh 가 docroot 를 통째로 갈아 끼우는 구조라, VPS 에서 따로 쓰는 파일은 다음 배포 때 지워진다. 종류·시간은 거의 안 바뀌므로 바뀌면 build.py 를 다시 돌리고 배포한다.
테라피스트 개인 페이지와 지역 페이지는 만들지 않았다(checklist 참고).

## 2026-10-19 — 정산 요약 크론의 평문 시크릿 제거

- `/root/massa_digest.sh` 에 notify 시크릿이 평문으로 박혀 있었다. 그런데 그 값은 10/18 교체 전의 **옛 값**이라
  **10/19 00:00 다이제스트가 `{"error":"unauthorized"}` 로 실패했다**(/var/log/massa_digest.log). 교체 스크립트가 크론 파일을 다시 만들지 못한 탓.
- 이제 스크립트는 실행할 때 `/root/massa/.env`(600) 의 `NOTIFY_SECRET` 을 읽는다. 저장소 `scripts/massa_digest.sh` 가 원본이다.
  `vps-notify-cron.sh` 는 같은 내용을 따옴표 heredoc 으로 만들고, `vps-rotate-notify-secret.sh` 는 더 이상 크론 파일을 고치지 않고 확인만 한다.
  교체 스크립트 5단계의 옛 값 하드코딩도 실행 시 .env 에서 읽은 OLD 로 바꿨다(저장소 이력에는 옛 값이 남아 있으나 이미 무효).
- 서버 백업: `/root/backup-digest-20261019080311/` (700, 안의 파일 600. 옛 값이 들어 있다).
- 검증: action 만 `__auth_check` 로 바꾼 임시 복사본 → `알 수 없는 action`(인증 통과, 메일 없음), 틀린 시크릿 → 401. crontab `0 0 * * * /root/massa_digest.sh` 그대로.
- 참고: 서버 시계가 KST 라 이 크론은 00:00 KST 에 돈다(스크립트 주석의 "09:00 KST" 와 다름). 동작은 그대로 뒀다.

### IndexNow (2026-10-19)
키 파일은 공개 값이다(검색엔진이 https://massaviet.com/<키>.txt 로 확인). site-src/indexnow-key.txt 를 지우거나 바꾸면 build.py 가 멈추거나 키가 바뀐다 — 바꾸지 말 것. 알림은 배포 때만 간다: 옛 sitemap 과 비교해 바뀐 주소만 보내므로 문구만 고친 페이지는 massage_content.UPDATED 처럼 lastmod 를 올려야 알림이 간다. 전부 다시 보내려면 VPS 에서 `python3 indexnow.py /없는경로 /srv/massaviet-web --all`.

## 2026-10-19 — 마사지사 수락 경로 (A안)

왜: 실제 예약 1건(MS-261019-3906)이 아무도 수락하지 않아 죽었다. 원인을 마사지사의
무관심으로 봤는데, 실제로는 **수락할 방법이 없었다.** 테스트로 확인한 경로는 이렇다.
푸시 도착 ✅ → 배너 클릭 → 알림 목록(클릭 동작 없음) → 끝. 예약 내역은 customer_id 로만
조회해서 마사지사로 받은 건은 구조상 안 보인다. 수락 버튼은 admin.html 에만 있고
massaviet.com/admin/* 는 oauth2-proxy 가 막는다 (302 → /oauth2/sign_in).

범위 결정 (A안): 파트너 화면 일습을 옮기지 않는다. 막혀 있는 것은 '수락할 수 없다' 하나다.
받은 신청 목록 + 수락/거절 + 채팅만 앱에 넣는다. 출퇴근·정산·일정은 콘솔에 그대로 둔다.
수락이 실제로 도는 걸 본 뒤에 나머지를 정한다.

왜 accept_booking() RPC 를 쓰는가: 같은 요청이 여러 마사지사에게 가 있을 수 있다.
update 로 하면 둘이 동시에 누를 때 둘 다 확정된다. RPC 가 묶음을 잠그고 한 명만 통과시킨다.
콘솔도 같은 함수를 쓴다 — 두 경로가 갈라지면 안 된다.

채팅: messages 테이블은 처음부터 양방향이다 (sender_role customer|provider).
화면만 손님 쪽으로 고정돼 있었다. 새 테이블·새 구독이 필요 없고 UI 만 더하면 된다.

테스트 계정: providers 47482472-7f32-4d7e-af2b-e97bd5dd83f5 '[TEST] massa owner'
(profile_id = 사장님). 인증 마크는 끄고 sort_priority -99. 끝나면 지운다.

## 2026-10-19 — 알림음 "마싸"

사장님이 녹음한 1.58초 파일을 44.1kHz 모노로 변환해 두 벌 만들었다.
  capacitor/assets/sound/massa.wav   안드로이드 res/raw 용
  capacitor/assets/sound/massa.caf   iOS 번들 용 (아직 안 붙임)
  capacitor/assets/sound/massa_source.wav  원본

채널 id 를 massa_booking → massa_booking_v2 로 올렸다. 안드로이드는 채널이 한 번
만들어지면 소리·중요도가 고정된다. id 를 그대로 두면 이미 깔린 사람에게 새 소리가
영영 안 먹는다. 앞으로 소리를 또 바꾸면 v3 으로 올려야 한다.

서버(send-push)도 channel_id 를 v2 로 바꿨다. 두 쪽이 같은 id 여야 이 채널이 쓰인다.
default_sound: true 는 남겨 뒀다 — Android 7.1 이하에서만 쓰이고, 그 구간은 기본음이어도 된다.

iOS 는 손대지 않았다. 번들에 massa.caf 를 넣으려면 Xcode 프로젝트를 건드려야 하고,
1.0.17 이 심사 중이라 지금은 올릴 수도 없다. 안드로이드에서 소리가 확인되면 그때 한다.

B안(파트너 화면 일습 이전)은 소리와 무관하다. 소리는 FCM 채널 + 음원이 정한다.
B 를 해도 음원을 안 붙이면 조용하고, 음원을 붙이면 B 없이도 소리가 난다.

## 2026-10-19 저녁 — iOS 1.0.17 철회, 1.0.18 로 통합

1.0.17 은 오늘 아침 제출본이라 오후 작업(수락 화면·채팅·알림음·출퇴근 …)이 하나도 없다.
승인돼도 아이폰 사용자에게는 달라지는 게 없고, 곧바로 1.0.18 로 덮어야 한다.
심사를 두 번 받을 이유가 없어 1.0.17 을 내리고 1.0.18 하나로 간다.
비용은 심사 줄에서 뒤로 가는 것뿐이다.

iOS 알림음이 안드로이드보다 한 단계 더 복잡한 이유:
안드로이드는 res/raw 에 파일을 복사하면 aapt 가 알아서 묶는다. iOS 는 APNs 가
aps.sound 로 적은 파일을 '앱 번들 최상위' 에서 찾는데, 파일을 폴더에 두는 것만으로는
번들에 들어가지 않는다. Xcode 프로젝트의 Copy Bundle Resources 에 등록해야 한다.
cap add ios 가 매 빌드마다 프로젝트를 새로 만드므로 CI 에서 xcodeproj gem 으로 매번 등록한다.

서버의 aps.sound 는 아직 "default" 다. 번들에 massa.caf 가 든 빌드가 사용자 손에
가기 전에 바꾸면, 옛 버전 사용자에게 없는 파일을 가리키게 된다.
scripts/vps-patch-ios-sound.sh 를 만들어 두고 1.0.18 이 올라간 뒤에 돌린다.

## 2026-10-19 밤 — 알림음이 안 난 진짜 원인: 구글 로그인이 앱 밖에서 끝났다

사장님이 짚어 준 단서("앱에서 구글 로그인하면 웹으로 간다")가 열쇠였다. 추적 결과:

  socialLogin() 은 네이티브면 redirectTo = massa://auth 로 보내고 외부 브라우저를 연다.
  그런데 (1) 안드로이드 빌드에 massa:// 인텐트 필터가 없었고 (iOS 에만 있었다),
         (2) GoTrue 의 ADDITIONAL_REDIRECT_URLS 에 massa:// 가 하나도 없었다.
  허용 목록에 없는 주소면 GoTrue 는 SITE_URL(app.massaviet.com) 로 되돌린다.
  → 로그인이 브라우저에서 끝나고, 앱은 세션을 못 받는다.
  → 앱이 세션이 없으니 setupPush 가 네이티브 토큰을 등록하지 못한다.
  → 사장님 계정에는 web 토큰만 쌓였고, 웹푸시는 소리를 못 낸다.

(2) 는 iOS 에도 해당한다. 스킴은 등록돼 있었지만 서버가 그 주소로 안 보내 줬다.
즉 양쪽 다 구글 로그인은 웹에서 끝나고 있었다. Jin 이 android 토큰을 가진 건
구글이 아닌 다른 방법으로 로그인했기 때문으로 보인다.

조치
  서버: ADDITIONAL_REDIRECT_URLS 에 massa://**, massa://auth 추가 후 auth 컨테이너 재생성.
        컨테이너 안에서 GOTRUE_URI_ALLOW_LIST 에 들어간 것 확인함.
  빌드: codemagic android-play 에 'URL 스킴 등록 (massa://)' 단계 추가.
        AndroidManifest 의 </activity> 앞에 인텐트 필터를 끼운다. 두 번 돌려도 안전하고,
        끝나고 grep 으로 확인해 없으면 빌드를 끊는다. 샘플 매니페스트로 검증함(XML 유효).

교훈 — 오늘 내가 두 번 넘겨짚었다. 토큰 수가 9→12 로 는 것을 보고 "폰이 demo 로
로그인했구나" 했는데 updated_at 을 보니 설치 전 시각이었다. FCM 의 "sent" 도
'기기에 떴다'가 아니라 'FCM 이 받아들였다'일 뿐이다. 확인할 수 있는 값이 있으면 먼저 본다.

## 2026-10-19 밤 — 로그인 경로 전수 점검

서버에서 확인한 사실
  활성 제공자: google · kakao · apple · email · phone (전부 켜져 있다)
  가입자: google 35 · apple 25 · email 25 · kakao 0  (카카오는 한 번도 성공한 적 없다)
  mailer_autoconfirm = true  → 이메일 확인 절차가 없다. 가입 즉시 확인 처리된다.
  ADDITIONAL_REDIRECT_URLS 에 massa://**, massa://auth 들어감 (오늘 추가)

이메일·비밀번호 로그인은 리디렉션을 쓰지 않는다 — 앱에서도 웹에서도 동일하게 동작한다.
Jin 이 android 토큰을 가진 이유가 이것으로 설명된다.

iOS 는 massa:// 스킴이 원래 등록돼 있었다. 빠진 건 서버 허용 목록뿐이었으므로,
이미 배포된 1.0.15 로도 구글·애플 로그인이 앱으로 돌아올 가능성이 크다. 새 빌드 없이 시험 가능.

카카오는 코드상 구글과 완전히 같은 경로다. 다만 저장소 밖 확인이 필요하다 —
카카오 개발자 콘솔의 Redirect URI 에 https://api.massaviet.com/auth/v1/callback 이 있어야 하고,
account_email 동의 항목이 켜져 있어야 한다 (꺼져 있으면 이메일을 못 받아 계정 생성이 실패한다).

고친 것 네 가지
  1) native.js — 딥링크를 버리지 않고 대기열에 쌓는다. onNativeAuthReturn 은 CDN 에서
     supabase-js 를 받은 뒤에야 생기는데, 앱이 꺼진 상태에서 massa:// 로 깨어나면
     그 전에 appUrlOpen 이 올 수 있었다. 로그인도 결제도 같은 구멍이었다. 20초까지 기다린다.
  2) 소셜 제공자 목록 — 실패를 캐시하지 않는다. 전에는 catch 에서 {} 를 넣었는데 {} 가 참이라
     한 번 실패하면 세션 내내 버튼이 사라졌다. 10초 타임아웃을 두고 다음에 다시 묻는다.
  3) OAuth 오류 — error / error_description 을 읽어 사용자에게 보여 준다. 전에는 버렸다.
     카카오를 처음 시험할 때 이게 없으면 원인을 못 찾는다.
  4) trackVisit — MassaNative.platform 을 쓴다. 전에는 IS_NATIVE_APP 이면 무조건 'ios' 라
     안드로이드 앱이 전부 ios 로 집계됐다. app_visit.platform 은 제약 없는 text 라 'pwa' 추가 안전.

남겨 둔 것
  reset.html 이 아직 api.moahagwon.com 을 본다 (지금은 살아 있다 — 401 응답 확인).
  계정 삭제 시 push_tokens 행이 남는다.

## 2026-10-20 새벽 — 오늘 내가 만든 회귀 두 건

솔직하게 적어 둔다. 오늘 밤 소리가 안 난 이유를 쫓다가, 원인 중 둘이 오늘 내 손에서
나온 것임을 알았다.

1) 채널 번호를 서버에서 먼저 올렸다.
   20:59 서버를 massa_booking_v2 로 바꾸고, 21:00 에 앱 코드를 고쳤다. 1분 차이지만
   앱 코드는 스토어 심사를 거쳐야 사용자에게 닿는다. 서버는 즉시 닿는다.
   그 사이 안드로이드는 존재하지 않는 채널로 온 푸시를 전부 버렸다.
   교훈: 서버와 앱이 같이 알아야 하는 값은 **앱이 먼저 깔린 뒤** 서버를 올린다.
   순서가 반대면 그 틈만큼 서비스가 죽는다.

2) 딥링크 스킴도 같은 실수였다.
   22:46 서버 허용 목록에 massa:// 를 넣었다. 받을 인텐트 필터는 1.1.105 에 있다.
   아이폰은 스킴이 원래 있어서 좋아졌지만, 안드로이드는 "웹으로 가지만 로그인은 됨"
   에서 "Found 에러로 막힘" 으로 **더 나빠졌다.**
   둘 다 되돌렸다. 1.1.105 가 풀리는 날 같이 되살린다.

### FCM 200 OK 는 배달 증명이 아니다 (다시 확인)
sendFcm 은 res.ok 만 보고 sent 를 센다. HTTP 200 은 구글이 받았다는 뜻이지
폰에 떴다는 뜻이 아니다. 16대 전부 200, 화면엔 아무것도 — 이 조합이 남긴 후보는
폰 쪽 알림 권한, 또는 죽었지만 아직 회수 안 된 토큰이다. 둘 다 아직 확인 못 했다.

### 구글 콘솔 등록 상태 (실제로 찔러 봄)
  api.moahagwon.com/auth/v1/callback  → 구글이 받아 준다 (등록돼 있음)
  api.massaviet.com/auth/v1/callback  → redirect_uri_mismatch (등록 안 돼 있음)
그래서 API_EXTERNAL_URL 을 지금 옮기면 모든 소셜 로그인이 죽는다. 콘솔 등록이 먼저다.

### 00:13 — 울렸다. 결론이 났다 (2026-10-20)
tallvietnam@gmail.com 으로 앱에서 **이메일+비밀번호** 로그인 → 00:10:40 에 android
토큰이 새로 등록 → 그 한 대에 쐈더니 소리·배너가 떴다.

그러니 알림 체계 자체는 멀쩡하다. 막혀 있던 건 그 앞 단계였다.

  구글/애플로 가입 → 로그인이 웹에서 끝남 → 앱에 세션 없음
  → 앱이 registerPush 를 영영 안 부름 → 네이티브 토큰 0개 → 알림이 올 곳이 없음

승인된 마사지사 15명 중 11명이 소셜 가입이고, 그 11명 전원이 토큰 0개다.
이메일로 가입한 Jin 만 토큰을 갖고 있다. 데이터가 정확히 이 설명과 맞는다.
"마사지사가 예약을 안 받는다" 의 뿌리가 여기였다. 게으름이 아니라 구조였다.

### 오늘 밤 확인된 것 / 아직 아닌 것
  확인됨: 안드로이드 네이티브 알림은 소리·배너까지 정상으로 동작한다.
  확인됨: 이메일 로그인은 앱 안에서 끝나고 토큰을 남긴다.
  아직:   "마싸" 커스텀 소리 — 방금 난 건 기본 알림음이다. 커스텀은 채널 v2 가 필요하고
          v2 는 1.1.105 에 있다. 1.1.105 출시 후 서버를 v2 로 올려야 들린다.
  아직:   iOS 는 토큰 0개. 아이폰에서 알림 권한을 실제로 허용한 적이 없다.
  아직:   "이 기기에서는 알림을 쓸 수 없습니다" 오표시 — 양쪽 플랫폼 다였다.
          23:41 에 고쳐 웹에는 올렸으나, 앱은 번들이라 1.1.105 / iOS 1.0.18 이 필요하다.

## 2026-10-20 새벽 — 활동 패널을 만들며

### 내가 또 추측으로 갈 뻔했다
`track_visit` 을 고치려고 인자 5개짜리로 새로 썼다. 실제 함수는 인자 3개였고
role 은 서버가 providers 를 조회해 직접 판정하고 있었다. 그대로 적용했으면
앱이 부르는 모양이 깨져서 유입 집계가 통째로 멈췄을 것이다.
적용 전에 `pg_get_functiondef` 로 원본을 읽어서 막았다. 규칙 10 이 한 일이다.
고친 뒤에는 insert 의 user_id 한 칸과 conflict 절 한 줄만 다르다.

### '열심히'를 무엇으로 잴 것인가
처음에 사장님은 방문 횟수를 원했다. 방문은 약한 지표라고 말씀드렸는데,
막상 열어 보니 수락률도 전원 0 이라 지금은 아무것도 못 잰다.
그래서 '기기 수' 를 같은 표에 넣었다. 이게 핵심이다 —
**기기 0 + 수락 0** 은 알림이 안 닿은 것이고, **기기 1 + 수락 0** 은 받고도 안 한 것이다.
같은 0 이 전혀 다른 뜻이다. 두 칸을 나란히 두지 않으면 사람을 잘못 판단한다.

### 숫자의 단위를 이름표에 적는다
'마사지사 22' 를 사람 수로 읽어서 명단의 15명과 안 맞는다는 신고가 있었다.
실제로는 방문 22회였다. 유입 타일과 표, 그래프 범례의 이름표에 전부 '방문' 과
단위를 붙였다. 집계 함수는 멀쩡했다 — 틀린 건 이름표뿐이었다.
대시보드에서 숫자 옆에 단위가 없으면 언젠가 누군가 오해한다.

## 2026-10-20 새벽 — 내가 성급했던 세 번

오늘 밤 세 번 실제 값을 끝까지 안 보고 결론을 냈다. 전부 규칙 10 위반이다.
적어 두는 이유는 다음 세션의 내가 같은 길로 가기 때문이다.

1) 기기 토큰. 토큰 수가 늘었다는 것만 보고 '그 폰이 demo 계정으로 붙었다' 고 했다.
   updated_at 을 보니 설치 전에 등록된 것들이었다. 사장님이 "너가 실제로 확인해봐"
   라고 해서야 봤다.

2) 시각. 관리자 화면의 '오후 11:50' 을 그대로 읽고 "예약은 30분 뒤" 라고 했다.
   화면은 베트남 시간이고 서버는 KST 였다. 실제로는 3시간 40분 **전**이었다.
   화면에 시간이 보이면 어느 시간대인지 먼저 확인해야 한다.

3) 크론. 발송 로그가 01:23 에서 05:32 까지 비어 있는 것을 보고 "크론이 멈췄다,
   내가 뭔가 깨뜨렸다" 고 했다. 스크립트는 claimed:0 이면 로그를 남기지 않는다.
   그 줄을 나는 몇 시간 전에 이미 읽었다. 빈 로그는 고장이 아니라 조용한 정상이었다.

공통점이 있다. 셋 다 **눈에 보이는 신호 하나**(토큰 수, 화면의 시각, 빈 로그)를
근거로 삼았고, 그 신호가 무엇을 뜻하는지 확인하지 않았다.
신호를 보면 그 다음에 할 일은 결론이 아니라 질문이다 — "이 값이 정확히 무엇인가."

## 2026-10-20 09:05 — 이번엔 순서를 지켰다

어젯밤 두 번 어긴 규칙 11 을 이번에는 지켰다.
Play 가 '게시됨' 이라고 말한 것만으로 서버를 올리지 않았다. 사장님 폰이 실제로
1.1.105 로 업데이트되고 토큰이 재등록된 것(09:01:37)을 확인한 뒤에 올렸다.
그 다음 발송에서 "마싸" 소리가 났다.

게시와 설치는 다르다. Play 자신도 같은 화면에서 "변경사항이 사용자에게 즉시
표시되지만 시간이 더 걸릴 수도 있습니다" 라고 적어 둔다. 그 문장이 규칙 11 의 근거다.

### 테스트 알림은 notice 로 보낸다
booking_new 는 수락될 때까지 30초마다 반복한다. 어젯밤 그걸로 테스트해서
13건이 동시에 울렸다. 이번에는 kind='notice' 로 보냈고 한 번만 울렸다.
scripts/vps-test-sound3.sh 가 그 버전이다. 앞선 두 스크립트는 booking_new 를 쓴다.

## 2026-10-20 — 플랜 B 를 고르며 바로잡은 것

사장님이 "앱에 다 넣으면 해결된다며" 라고 하셨는데, 절반만 맞다.
어제의 B 는 **화면을 어디에 둘 것인가** 였다. 오늘 찾은 고장은 **로그아웃 후 소셜로
다시 로그인하면 푸시 토큰이 안 생긴다** 는 것이고, 이건 화면 위치와 무관하다.
화면을 다 옮겨도 구글로 가입한 11명은 여전히 알림을 못 받는다. 그래서 같은 빌드에
푸시 재등록 수정을 같이 넣는다. App Link 는 쓰지 않는다 — 사장님이 그건 빼자고 했다.

### 오늘 확인된 사실
- tallvietnam 의 android 토큰이 09:01:37 에 생겼다가 로그아웃 후 사라졌다.
  register_push_token 은 token 을 키로 덮어쓰므로, 다른 계정으로 옮겨졌다면
  그 이름으로 남아야 한다. 없다는 건 지워졌다는 뜻이다.
- 구글 로그인 자체는 성공한다 (세션 생성 09:09:47, 09:17:36).
  딥링크도 앱까지 간다 (안드로이드가 "앱으로 열까요" 를 물었다).
  남은 건 앱 안에서 세션을 세운 뒤 푸시를 다시 등록하지 않는 것.
- "Found" 는 api.moahagwon.com 에 남은 302 본문이다. 앱은 이미 떠 있고 그 창은 잔해다.
  보기 싫지만 로그인을 막지는 않는다.

### 내가 만든 맹점 하나
app_visit 의 user_id 를 coalesce(기존, 새값) 으로 짰다. 하루 한 기기에 한 줄이라
계정을 바꿔도 처음 사람이 남는다. 그래서 "앱이 지금 누구로 로그인했나" 를 이걸로는
알 수 없다. 계정 전환을 봐야 한다면 규칙을 뒤집어야 한다 (새 값 우선).
지금은 급하지 않아 그대로 둔다.

### 플랜 B 를 옮기며 줄인 것 (2026-10-20)
콘솔에는 파트너 화면이 12개 있다. 그중 앱으로 옮긴 건 넷뿐이다 —
받은 신청·출퇴근(어제), 영업시간·정산(오늘).
AI 가격 분석·AI 일정 추천·직원 관리·이벤트·GPS·내 가격은 콘솔에 남겼다.
마사지사가 하루에 하는 일은 '신청 받고, 가고, 끝내고, 돈 받는 것' 이다.
그 길에 없는 화면을 앱에 넣으면 정작 필요한 버튼을 못 찾는다.

'내가 맡은 예약' 도 따로 만들지 않았다. 진행 중인 일은 '받은 신청' 에 이미 떠 있고
끝난 일은 '정산' 의 최근 결제에 있다. 세 번째 목록은 같은 것을 또 보여 줄 뿐이다.

## 2026-10-20 — iOS 제출에서 막혔던 두 가지

1) 버전 번호. capacitor/package.json 이 1.0.17 인 채로 빌드하면 업로드가 거부된다.
   App Store Connect 에서 '배포 준비됨' 은 **이미 배포됐다** 는 뜻이다. 출시 대기면
   '출시 대기 중' 이라고 나온다. 이걸 거꾸로 읽고 사장님께 A/B 선택지를 드렸는데,
   애초에 누를 버튼이 없었다. 공개 App Store 페이지의 버전 기록을 보고서야 확인했다.
   **판단이 서지 않으면 공개 페이지를 본다. 거기엔 사실만 있다.**

2) 심사 제출이 '예기치 못한 오류' 로 막혔다. 진짜 이유는 아래 줄에 있었다 —
   "이 버전에서 업데이트되는 사항 · 반드시 기입해야 하는 필드입니다".
   이 앱은 한국어·베트남어 두 언어를 지원하고, **언어마다** whatsNew 를 채워야 한다.
   한국어만 쓰고 제출해서 막혔다. 다음부터 두 언어를 같이 쓴다.

### textarea 를 고를 때
getElementById('whatsNew') 로 집는다. 처음에 querySelectorAll('textarea')[0] 로
썼는데 그건 promotionalText 였다 — 운 좋게 라벨 매칭이 먼저 걸려 description 을
덮어쓰지 않았을 뿐이다. id 가 있으면 id 로 집는다.

### 알림 반복 시간을 바꿀 때 보는 곳 (2026-10-20)
claim_unpushed_notifications() 안의 숫자 둘이 전부다.
  push_tries < N        몇 번 울릴지 (30초 간격이므로 N/2 분)
  created_at > now() - interval 'M minutes'   그 창 안에서만 재발송
M 은 N/2 보다 1분쯤 커야 한다. 크론이 30초 격자로 돌아 마지막 울림이 잘릴 수 있다.

fanout_stale_bookings(p_wait_min=10) 과 맞물려 있다. 마사지사 알림이 끝나는 시점과
전파 시점이 같아야 공백이 없다. 한쪽만 바꾸면 조용한 구간이 생긴다.

## 2026-10-20 — 오늘 네 번, 같은 실수를 했다

전부 '화면의 라벨을 보고 뜻을 확인하지 않은' 것이다.

1. 토큰 수가 늘었다 → "그 폰이 demo 로 붙었다" (updated_at 안 봄)
2. 화면의 '오후 11:50' → "30분 뒤" (베트남 시간인 걸 안 봄, 실제론 3시간 40분 전)
3. 발송 로그가 비었다 → "크론이 멈췄다" (claimed:0 이면 로그를 안 남긴다)
4. Play 의 '임시 버전: 1.1.106' → "출시 완료" (임시 = 초안)
   App Store 의 '배포 준비됨' → "출시 대기" (실은 이미 배포됨)

네 번 다 **상태 문자열 하나를 근거로 결론을 냈다.** 공통 교훈은 하나다.
상태 라벨을 보면 그 다음은 결론이 아니라 질문이다 — "이 단어가 정확히 무엇을 뜻하나."
그리고 가능하면 **바깥에서 확인한다.** App Store 는 공개 제품 페이지의 버전 기록,
Play 는 출시 탭의 'Google Play에 제공됨' 표기가 사실이다. 콘솔 요약줄은 아니다.

사장님이 "뭔가 이상한데" 라고 세 가지 증상을 말해 주지 않았으면 그대로 넘어갔을 것이다.
마사지사 13명에게 "업데이트하세요" 라는 안내까지 보낼 뻔했다 — 업데이트가 없는데.

## 알림 메일이 조용히 죽어 있었다 (2026-10-21)

상담 폼을 붙이고 끝에서 끝까지 확인하다 발견했다. 폼은 제대로 넣었는데
메일이 안 왔다. `net._http_response` 를 보니 이렇게 돌아와 있었다.

```
status_code | body
        401 | {"error":"unauthorized"}
```

폼 문제가 아니었다. DB 의 `app_settings.notify.secret` 과 엣지 함수의
`NOTIFY_SECRET` 이 서로 달랐다. 길이는 둘 다 48자라 눈으로는 똑같아 보였다.
9월에 시크릿을 회전할 때(#41) 함수 쪽 `.env` 만 바꾸고 DB 쪽을 안 바꿨다.

**그래서 그 뒤로 DB 트리거가 띄우는 관리자 메일이 전부 안 나갔다.**
입금 신고 알림도 포함이다. 트리거가 이렇게 생겼기 때문에 아무도 몰랐다.

```sql
exception when others then
  raise warning '입금 알림 전송 실패: %', sqlerrm;
```

알림은 부수적인 일이라 실패해도 본 작업은 저장돼야 한다 — 그 판단 자체는 맞다.
문제는 **실패가 아무 데도 남지 않았다**는 것이다. warning 은 아무도 안 읽는다.

교훈 두 개.

1. **값을 두 군데 두면 반드시 어긋난다.** 시크릿·채널 id·redirect_uri 처럼
   양쪽이 같아야 도는 값은, 바꿀 때 양쪽을 한 번에 바꾸는 스크립트로 묶어야 한다.
   (어제 안드로이드 알림 채널에서 이미 같은 일을 겪었다 — CLAUDE.md 11번.)
2. **조용히 실패하는 길은 주기적으로 찔러 봐야 한다.** 이번엔 새 기능을
   끝에서 끝까지 확인하다 우연히 걸렸다. 우연이 아니었으면 계속 몰랐을 것이다.

고친 뒤 재시도해 Resend 가 200 과 메일 id 를 돌려주는 것까지 확인했다.

## 2026-10-22 미수락 예약 재배정 대상 변경 (사용자 지시, 채널 세션에서 작업)
- scripts/sql-fanout-push-ward.sql 로 fanout_stale_bookings 교체. 적용 전 정의 백업 VPS /root/backups/fanout_stale_bookings_before_20261022.sql.
- 바뀐 점: display_name '[TEST]%' 제외 / 알림(push_tokens) 켠 마사지사만, 없을 때만 나머지 / 손님 ward_code 를 ward_codes 에 가진 사람 먼저.
- 계기: MS-261022-4642(Kun, 10/22 20:00) 가 10분 미수락으로 5명에게 재배정됐고 그중 [TEST] massa owner 가 있었음. 같은 조건으로 다시 돌리면 Jin·Thảo 만 나오는 것 확인.
- 알림 꺼진 마사지사에게는 VPS 크론 /root/massa_booking_mail.py(5분마다, 30분 간격 재발송)가 가입 메일로 알린다(채널 프로젝트 ops/).

## 2026-10-22 손님 예약 확정 알림 메일 대체 (채널 세션)
- 계기: MS-261022-1408 확정 알림(booking_confirmed)이 손님 기기 없음(no_device)으로 끝나고 메일도 안 감. 메일 대체 대상이 booking_new·approved·notice·info 뿐이었음.
- 저장소 functions/send-push/index.ts 가 서버보다 오래돼 있어(메일 대체 없음) 먼저 서버본을 반영(0619a1a). 그다음 booking_confirmed 추가, 메일 꼬리말의 '넘어간다' 경고는 마사지사용(booking_new·approved)에만, 손님에게는 알림 켜기 안내(베트남어·한국어).
- 배포: /root/massa/volumes/functions/send-push/index.ts (백업 /root/backups/send-push.index.ts.bak-20261022), massa-edge-functions 재시작 후 healthy, send-push 호출 정상(claimed:0).
- 채팅 점검: messages 에 알림 트리거가 없고 화면은 열 때만 불러온다(실시간·주기 갱신 없음). 그래서 상대가 메시지를 보내도 알림이 없다. Jin 이 13:22 손님에게 보낸 첫 메시지(2자)에 손님 답 없음. 고칠지 사용자 결정 대기.

## 2026-10-22 채팅 알림 + 실시간 (사장님 "고쳐")
- 문제: messages 에 알림 트리거가 없었고, supabase_realtime publication 이 비어 있어 앱의 postgres_changes 구독(채팅창·알림 토스트)이 아무것도 받지 못했다. 앱 코드는 이미 구독하고 있었다 — 서버 쪽만 빠져 있었다.
- scripts/sql-chat-notify.sql: trg_notify_new_message → 받는 사람에게 notifications. 예약별 첫 알림 'chat_first'(기기 없으면 메일), 이후 'chat'(푸시만). 같은 사람·같은 예약 2분 안 재알림 없음. 알림 실패가 메시지 저장을 막지 않는다.
- publication 에 messages·notifications 추가 → 채팅창 실시간 갱신, 앱 안 알림 토스트가 iOS 포함 재빌드 없이 동작.
- send-push: TITLE·MAIL_SUBJ 에 chat/chat_first, 메일 대체 목록에 chat_first.
- index.html: 채팅 알림 탭 → 마사지사는 받은 신청 탭, 손님은 내 예약 (iOS 는 다음 빌드부터).
- 검증: 롤백 트랜잭션에서 Jin→손님 2건(두 번째는 2분 제한으로 생략), 손님→Jin 1건 → chat_first 2건 확인.
- 16:12 KST 사장님 승인으로 MS-261022-1408 손님에게 Jin 의 13:22 메시지 알림을 수동 발송 (chat_first → no_device+emailed).

## 2026-10-22 시험 마사지사 삭제 (사장님 지시)
- providers '[TEST] massa owner' 1건 삭제. 딸린 provider_kyc 1건도 같이 지워짐. 로그인 계정(관리자, 사장님 본인)은 그대로 둠.
- 취소된 예약 MS-261022-8880 은 남고 provider_id 만 비워짐(SET NULL).
- 삭제 전 백업: VPS /root/backups/test_provider_before_delete_20261022/ (providers·provider_kyc·예약 참조 CSV).
- 남은 마사지사 16명, 이름에 test 들어간 곳 0.

## 2026-10-22 16:25 Quyên·Lê thị bé nhiên 출근을 관리자 권한으로 켬 (사장님 지시)
- 둘 다 승인됐지만 알림 기기 0대라 guard_provider_push 때문에 본인이 출근을 못 켜는 상태였다. 사장님: 사용법을 몰라서일 수 있으니 우리가 켜자.
- 관리자 jwt claims 를 세팅한 트랜잭션에서 is_active=true. 웹 목록 마사지 카드 13 → 15 확인.
- 둘 다 기기가 없으므로 새 예약은 massa_booking_mail.py 메일(30분 간격)로 알린다. 넘겨주기(fanout)에서는 같은 도시에 알림 켠 사람이 있으면 뒤로 밀린다.
- 한 번 끄면 알림을 켜기 전까지 본인이 다시 켤 수 없다(가드 그대로).

## 2026-10-22 관리자 화면 버튼 점검
- 지표(/admin): 새로고침이 활동 표를 안 불렀음(f33a14f). 승인·제재·인증메뉴 뒤 활동 표 갱신 + 인증메뉴 실패 알림(5333686).
- 운영 콘솔(/admin/console, app 의 admin.html): 결과를 안 보던 저장 12곳에 실패 알림. 출근 스위치는 거부되면 되돌린다(29aaf8d).
- 두 화면의 승인 동작이 다르다: 콘솔 승인은 is_active 를 같이 켜고, 지표 승인은 안 켠다(알림 켜고 영업 시작하라고 안내). 통일은 사장님 결정 대기.
- Thanh hà(cf32fcbf): 승인·서류 완비지만 provider 의 profile_id 가 demo@massa.app(스토어 심사 계정)이다. 활동 표의 기기 24대는 그 계정의 기기. 켜면 예약 알림이 본인이 아니라 심사 계정 기기로 간다 → 켜지 않음. 본인 계정 연결이 먼저.
- 16:49 사장님 지시로 Thanh hà 출근을 관리자 권한으로 켬(위험 설명 후 결정). 손님 노출 16명. 예약 알림은 demo@massa.app 기기로 가고, 기기가 있으므로 메일 대체도 안 간다 — 본인 계정 연결이 남은 일.

## 2026-10-22 Thanh hà 가 왜 demo 계정에 묶였나 (조사만, 변경 없음)
- 로그인 화면이 demo@massa.app / massa1234 를 미리 채워 두고 있었다(148f269, 08-29 11:29 KST 에 제거).
- demo 계정 로그인 기록: 08-29 03:35·03:52 UTC → 04:03~04:05 UTC Thanh hà 신청 4건(같은 사진) → 승인 1건만 남김(10-04 정리).
  제거 커밋 2시간 뒤지만 TWA/서비스워커 캐시나 브라우저 자동완성으로 옛 화면이 쓰였을 가능성이 크다. 누가 눌렀는지는 기록으로 확정 불가.
- demo 계정 로그인 62회. 최근 세션은 OnePlus8Pro 웹뷰 + 구글 IP(66.102·74.125·192.178) → 구글 플레이 심사/사전 테스트 기기. 알림 기기 24대도 그쪽(android, 10-18~21).
- 노출 문제: app.massaviet.com 에서 와이어프레임 html(데모 비밀번호 포함)·codemagic.yaml·google-services.json·index.html.bak·sql/*.sql 이 200 으로 열린다. 저장소도 공개라 비밀번호는 GitHub 에도 있다.
  demo 계정으로 로그인하면 Thanh hà 의 파트너 화면(서류·계좌)에 접근할 수 있다.
- 16:58 배포 스크립트에서 시안 html·twa·sql·*.yaml·google-services.json·*.bak-*·.vercelignore 제외 후 재배포(7c054da). 6개 주소 404 확인, index·sw·manifest·assetlinks·config·privacy 200 그대로. 옛 배포가 남긴 .vercelignore 는 서버에서 직접 지움(rm -rf DIR/* 가 점 파일을 못 지운다).
- 남은 일: demo 계정 비밀번호 변경(사장님) + 애플·구글 심사 정보 갱신, Thanh hà 본인 계정으로 이전.
- 17:00 사장님: Thanh hà 는 이메일이 없지만 전화·지역이 있으니 그대로 넣어 둔다. 예약이 오면 관리자 알림(booking_new 는 admin 에게도 감)을 보고 전화로 연결.

## 2026-10-22 19:05 관리자 예약 목록에서 넘겨준 사본 숨김 (20a8933)
- 사장님 질문: 확정되면 취소된 사람들은 이력에서 지워야 하지 않나 → 지우지 않는다(넘겨주기 '이미 받은 사람 제외'·활동 표 받음/수락률이 이 행을 쓴다). 화면에서만 숨긴다.
- 기준은 손님 앱(10-14~)과 같다: status=cancelled·cancelled_by=system·같은 group_id 에 살아 있는 줄이 있음.
- 지표 /admin: '넘겨준 내역 보기' 체크(bkfan), 숨긴 수를 안내 줄에 표시, 상태별 숫자도 숨긴 뒤 기준. 콘솔: abFan 체크, 상태로 거른 경우를 위해 묶음 상태를 따로 조회.
- 지금 DB 예약은 6건(확정 1 + 사본 5) → 관리자 목록 기본 1건.
- 20:21 사장님 지시: 방금 승인한 Nguyễn Thị Vui(응에안, 알림 기기 1대) 출근을 관리자 권한으로 켬. 승인 시 출근 자동 켜기 통일은 아직 미결.
- 20:23 지표(/admin) 승인도 출근을 같이 켜도록 바꿈(콘솔과 통일). 승인 알림 문구도 '이제 고객 목록에 보입니다 + 알림 켜 두세요'로.

## 2026-10-22 22:15 마사지사 마지막 접속 시각
- admin_provider_activity 에 last_seen = greatest(app_visit.created_at, auth.sessions.updated_at, auth.users.last_sign_in_at). 10-20 이전 사람도 나온다. 백업 /root/backups/admin_provider_activity_before_20261022.sql.
- 지표 활동 표: '마지막 접속' 칸을 알림 옆(폰에서 스크롤 없이 보이게)으로 옮기고 'N분/시간 전' 또는 날짜·시각(하노이). 3일 넘으면 붉게.
- Thanh hà 의 값은 demo 계정(구글 심사 기기) 접속이라 본인 접속이 아니다.
- 22:20 지표 화면 표 중 정렬이 없던 두 개(마사지사 활동, 쿠폰)에 머리칸 정렬(▲▼) 추가. 나머지 4개(예약·유입·회원·마사지사 명단)는 원래 정렬됨. 운영 콘솔은 표가 아니라 카드 목록+정렬 선택이라 해당 없음.

## 2026-10-22 23:40 애드센스 심사 준비
- massaviet.com 전 페이지 head 에 애드센스 코드(ca-pub-9553196987277637, 모아학원과 같은 계정) + /ads.txt. build.py 가 생성(7aa0d6c). 배포 후 ads.txt 200, 페이지 4곳 코드 확인.
- 남은 일: 애드센스 콘솔에서 massaviet.com 사이트 추가·심사 요청 (사장님 계정).

## 2026-10-23 손님 기본정보 필수 + 마사지사에게 손님 정보 표시 (사장님 지시)
- 예약 전 필수: 성명·전화·성별·국적(이메일은 계정). askContactIfMissing 확장. 서버도 trg_require_customer_basics 로 막는다(손님 본인 insert 만, 크론·관리자 통과). 옛 iOS 빌드는 서버 메시지로 계정 화면 입력 안내.
- 마사지사 받은 신청 카드에 👤 이름·국적·성별·이용 횟수·노쇼/임박취소 (provider_booking_customers RPC, 자기 신청·관리자만). 전화·이메일은 안 준다 — 직거래 방지 원칙.
- 시험: 정보 빠진 손님 예약 → profile_required 거부(롤백). Jin 은 자기 예약 손님 조회됨, Kun 은 0건.
- 당시 손님 104명 중 전화 15·국적 45·성별 46명만 입력.

## 2026-10-23 아이폰 알림 토큰이 한 번도 저장되지 않은 이유
- 사장님 제안: 가입·로그인 때 알림을 강제하자. 조사해 보니 강제 화면(showPushGate)·서버 가드(guard_provider_push)는 이미 있었다.
- 실제 원인은 아이폰. push_tokens 에 ios 0건(android 29·web 5). 아이폰으로 들어온 마사지사 4명도 0건.
  Capacitor 푸시 플러그인은 AppDelegate 의 didRegisterForRemoteNotificationsWithDeviceToken 에서
  .capacitorDidRegisterForRemoteNotifications 로 토큰을 넘겨 줘야 registration 이벤트를 낸다. cap add ios 템플릿엔 없다.
  register() 는 성공으로 끝나므로 registerPush 가 true → 권한만 보던 강제 화면도 안 떴다.
- 결정: 권한 상태가 아니라 서버에 기기가 있는지(provider_has_device)로 판단해 화면을 띄운다. '나중에' 는 남긴다(권한창 고장 시 갇힘 방지).
- 결정: 기기 0대인 출근 중 14명은 끄지 않는다. 아이폰은 1.0.20 전까지 켤 방법이 없고, 끄면 메일 대체 알림까지 끊긴다.
- 관리자 승인·관리자 출근 켜기는 가드를 건너뛴다(10-19 결정, 10-22 승인 시 자동 출근). 이 구멍은 그대로 두고 앱 화면으로 메운다.
- 1.0.19 는 2026-10-21 출시됨(공개 조회) → 1.0.20.


## 2026-10-27 매장 지도 화면 — 결정과 근거
- 마사지사는 지도에 올리지 않는다(사장님 안전 결정). 옛 `renderMap` 은 `CACHE.providers` 좌표를 찍고 있었으므로 그 부분을 통째로 걷어낸다.
- 새 화면을 따로 만들지 않고 기존 `map` 화면(스파 안내의 지도 버튼)을 바꾼다. 들어오는 길이 이미 있고, 옛 화면을 남기면 마사지사 위치가 계속 보인다.
- 타일은 `tile.openstreetmap.org` 표준 타일, 출처 표기 `© OpenStreetMap contributors` 를 지도 오른쪽 아래에 항상 보인다. API 키가 없다.
- Leaflet 1.9.4 는 jsdelivr 에서 SRI(integrity) 를 붙여 지도 화면을 처음 열 때만 불러온다. 첫 화면 로딩을 늘리지 않으려는 것이다.
- `stores` 에는 사진 컬럼이 없다. 그래서 `photo_url`(nullable) 추가 마이그레이션만 써 두고 적용은 리드가 한다. 앱은 `photo_url` 이 비면 업종 아이콘을 둥근 핀에 넣는다.
  앱이 `select('*')` 라 컬럼이 먼저 생겨도(옛 앱) 나중에 생겨도(새 앱) 깨지지 않는다 — 11번 규칙(서버·앱 순서)에 걸리지 않는다.
- 읽기 권한은 이미 있다 — `stores_public_read`(SELECT, USING true), anon·authenticated SELECT 권한. RLS 변경 없음.
- ★ 확인된 데이터 문제 — `stores` 8곳의 좌표는 실제 위치가 아니다. 위도 21.016→21.044 를 0.004 씩, 경도 105.812/824/836/848 을 돌려 가며 넣은 시드 격자다(2026-07-07 시드).
  실제 지도에 찍으면 실존 업체(롯데호텔 하노이, Long Bien Golf Course 등)가 엉뚱한 자리에 보인다. 배포 전에 좌표를 실제 값으로 고치거나 지도 노출을 미뤄야 한다.
- ★ 같은 맥락 — Z-19 에서 확인한 대로 이 매장들은 제휴가 아니다(`is_partner` 는 롯데호텔만 true 이나 사용자 확인상 약정 없음). 그리고 `openStoreDtl` 은 여전히 목업 `STAFF_POOL` 마사지사 3명을 '소속 마사지사'로 보여 준다. 이번 작업 범위 밖이라 손대지 않았다.
- 팝업에서 `매장 상세` 버튼을 뺐다. `openStoreDtl` 은 일반 스크립트에 있는데 거기서 부르는 `avatarImg` 는 모듈 스크립트 안에만 있어서 원래부터 `avatarImg is not defined` 로 멈춘다(Playwright 로 직접 호출해 확인). 동작하지 않는 버튼은 App Store 4.0 리젝 사유이고, 고치면 목업 마사지사가 '소속'으로 보인다. 그래서 팝업은 사진·이름·지역만 보인다.

## 2026-10-27 마사지사 사진 핀 지도 — 결정과 근거
- 사장님 결정으로 오전 결정('마사지사는 지도에 안 올린다')을 뒤집는다. 대신 위치는 마사지사가 직접 고른 대략 위치(약 1km)만 쓴다. 실시간 위치·집 주소·예약 장소는 쓰지 않는다.
- 사진 — providers.photo_url / photo_urls(공개 버킷 provider-photos). 신청 화면과 승인 후 '내 정보·서류 저장'에서 이미 바꿀 수 있다. 신분증·계좌 서류는 비공개 버킷 kyc-docs·provider_kyc 라 지도와 무관하다. 업로드 기능은 새로 만들지 않는다.
- 저장 — providers.lat/lng 를 그대로 쓴다(지금 19명 전원 null, 앱 어디서도 쓰지 않던 칸). 본인 수정은 이미 허용돼 있다(RLS providers_owner_update·admin_or_self_update, guard_provider_write 허용 목록에 lat·lng 포함).
- 정밀 좌표 차단 — 앱도 반올림해서 보내지만, 서버 트리거가 다시 round(…, 2) 한다. 앱을 고쳐 보내도 DB 에는 둘째 자리까지만 남는다.
- 읽기 — providers_public_read(USING true)로 이미 공개다. 저장값이 이미 반올림이라 새 RPC 를 만들지 않는다.
- 지도에 찍는 사람 — 손님 목록과 같은 기준(is_active=true, application_status='approved'), CACHE.providers 를 그대로 쓴다. 같은 칸(같은 반올림 좌표)은 핀 하나+인원 숫자, 누르면 목록.
- 매장(stores)은 지도에서 뺀다. 좌표가 시드 격자라 실제 지도에 찍으면 틀린다. 실제 좌표가 들어오면 다시 올린다.
- 11번 규칙 — 새 API 계약이 없다(기존 칸·기존 읽기). 트리거는 옛 앱에 영향이 없다(옛 앱은 lat/lng 를 쓰지 않는다). 그래서 SQL 먼저 적용 → 웹 배포 → 스토어 빌드 순서가 안전하다.
- ★ 따로 본 위험 — providers_public_read 가 USING true 라 last_lat·last_lng·last_seen_at(실시간 위치 칸)도 누구나 읽을 수 있다. 지금은 19명 전원 null 이고 앱이 쓰지 않지만, 누가 쓰기 시작하면 바로 샌다. 이번 범위 밖이라 손대지 않았다.- 위치 고르기 화면은 승인 안내 칸(파트너 되기 → 신청 화면 위 '승인 완료' 상자)에 버튼으로 붙였다. 마사지사가 자기 정보를 고치는 곳이 여기뿐이다. 핀은 0.01 칸에 붙어 움직여서 '대략'이라는 점이 눈에 보인다.
- 한 명 핀은 바로 프로필, 여러 명 칸만 목록 팝업. 지도에는 이름·사진만, 전화·주소·정확한 좌표는 없다.
- 매장(stores)은 지도에서 빠졌다. 실제 좌표가 들어오면 openMap 에 다시 올린다(이전 구현은 f9568ee 참고). CACHE.stores 와 다른 매장 화면은 그대로다.
- 승인 안내 칸 자체 문구는 원래 한국어만이다(이번에 고치지 않았다). 새 버튼·시트 문구는 4개 언어 번역을 넣었다.

## 2026-10-27 마사지사 실시간 위치 — 결정과 근거
- 사장님 결정으로 오늘 오후의 '마사지사 사진 핀 지도'를 철회한다. 예약 전에는 대략 위치도 보이지 않는다. 대신 배민처럼 '출발 → 도착' 사이에만, 그 예약 당사자에게만 위치를 보인다.
- 저장 위치 — 새 표 `booking_locations`(booking_id 기본키, 예약당 최신 한 줄). 기록(이력)은 남기지 않는다. 필요한 것은 '지금 어디'뿐이고, 이력은 더 큰 개인정보다.
  providers.lat/lng·last_lat/last_lng 는 providers_public_read(USING true)라 누구나 읽는다. 실시간 좌표를 거기 두면 바로 샌다.
- 쓰기 — 담당 마사지사(providers.profile_id 또는 owner_id = 본인, 가드와 같은 기준)이고 예약이 on_the_way 일 때만 insert/update. delete 권한은 주지 않는다. updated_at 은 트리거가 서버 시각으로 덮는다.
- 지우기 — bookings.status 가 on_the_way 를 벗어나면(도착·취소·완료 무엇이든) 트리거가 그 줄을 지운다. 도착 뒤에는 손님도 위치를 못 본다.
- 읽기 — 그 예약의 손님, 담당 마사지사, 관리자(is_admin()). 다른 손님·anon 은 0건.
- 실시간 — supabase_realtime 발행에 표를 추가한다. Realtime 은 구독자의 RLS 로 거른다. 연결이 끊겨도 보이게 15초 폴링을 같이 둔다.
- 상태 전환 — 가드(guard_booking_write)가 담당 마사지사의 status 변경을 이미 허용하고, 정책 bookings_admin_update 도 담당 마사지사를 허용한다. 새 RPC 를 만들지 않고 앱이 `.eq('status', 이전 상태)` 로 조건부 update 한다(두 번 눌러도 한 번만 바뀐다).
  가드는 전환 순서를 검사하지 않는다(예: requested → on_the_way 도 서버는 막지 않는다). 원래 그랬고 이번 범위 밖이다.
- 알림 — notify_booking_event 가 on_the_way 로 바뀌면 손님에게 'booking_on_the_way' 알림(테라피스트가 출발했습니다)을 이미 넣고, trg_kick_send_push 가 푸시를 보낸다. 앱의 알림 누르기도 이미 내 예약으로 간다. 새 코드 없음.
- 포그라운드만 — 웹 watchPosition 은 화면이 꺼지거나 앱이 뒤로 가면 멈춘다. 사장님 결정대로 백그라운드 위치는 쓰지 않는다. 보내기는 10초에 한 번으로 묶는다(위치가 더 자주 와도).
- 11번 규칙(서버보다 앱 먼저?) — 새 표는 옛 앱이 모르는 것이라 먼저 만들어도 옛 앱에 영향이 없다. 반대로 새 앱이 표보다 먼저 나가면 '출발'은 되지만 위치 저장이 실패한다. 그래서 SQL 먼저 → 웹 배포 → 스토어 빌드.
  반올림 트리거 제거도 옛 앱에 영향이 없다(옛 앱은 providers.lat/lng 를 쓰지 않는다. 19명 전원 null).
- providers 노출 (추가 작업) — 칸 권한(column grant)은 쓰지 않았다. 스토어의 옛 앱이 providers 를 select('*') 로 읽고, 칸 하나라도 막으면 '*' 전체가 permission denied 가 되어 목록이 죽는다(sql-hide-provider-phone.sql 과 같은 판단).
  view 로 바꿔치기(providers 를 view 로, 원본은 다른 이름)는 안 했다. 쓰기(INSTEAD OF)·임베딩·다른 함수·정책이 모두 providers 를 이름으로 부르고 있어 바뀌는 범위가 너무 크다.
  대신 phone 때 쓴 방식을 넓혔다 — 칸은 남기고 값만 `provider_private`(본인·관리자 읽기, 직접 쓰기 없음)로 옮기고, 이후 들어오는 값도 트리거가 옮긴 뒤 providers 에는 null 로 남긴다. 옛 앱의 select('*')·insert·update 가 그대로 돈다.
  옮긴 칸 — 위치(lat·lng·last_lat·last_lng·last_seen_at), 연락처(zalo·kakao), 보정 전 원본 사진(photo_url_orig·photo_urls_orig). 지금 값이 있는 것은 원본 사진 2명뿐이다.
  손님 앱은 providers.lat 가 비면 활동 프엉 중심을 쓴다(19명 전원 이미 null) — 동작이 바뀌지 않는다. zalo·kakao 는 관리자에게만 보이던 칸이다(값 0건).
  행 — 공개 읽기를 승인된 행만으로 줄였다. 신청 중·반려된 사람은 본인·관리자만 본다(providers_owner_read). 지금은 19명 전원 승인이라 목록 변화 없음.
  남긴 것(트레이드오프) — reviewed_by·reject_reason·reject_count·penalty_floor·fee_tier*·deposit_code·founding_no·sort_priority·profile_id·owner_id 같은 내부 칸은 여전히 누구나 읽는다. 위치·연락처가 아닌 운영 칸이고, 막으려면 칸 권한이 필요해 옛 앱이 깨진다. 손님 앱이 penalty_level·suspended_until 은 실제로 쓴다(목록 정렬·정지 숨김).
  알려진 부작용 — admin.html 의 파트너 위치 패널(last_lat 표시)은 '미설정'으로 보이고, 관리자 화면의 zalo·kakao 줄도 비게 된다. 둘 다 지금 값이 없다.
- 안드로이드 확인 — 스토어의 안드로이드 앱은 TWA 가 아니라 Capacitor 네이티브다(codemagic android-play: `npx cap add android`, native.js 가 navigator.geolocation 을 플러그인으로 바꿈). 그런데 매니페스트 패치는 massa:// 스킴만 넣고 위치 권한은 넣지 않는다. @capacitor/geolocation 8.2.2 의 자체 매니페스트는 비어 있고 README 가 ACCESS_COARSE_LOCATION·ACCESS_FINE_LOCATION 을 앱에 넣으라고 한다. 그래서 안드로이드 앱에서는 위치 요청이 실패할 것이고, 앱은 '위치 권한' 토스트를 띄우고 공유를 끈다. iOS 는 NSLocationWhenInUseUsageDescription 이 있어 포그라운드에서 동작한다. 웹(app.massaviet.com)은 브라우저 권한으로 동작한다.
- 화면 — 손님 지도는 별도 화면이 아니라 시트로 띄운다. 닫기 버튼에서 구독·타이머·지도를 확실히 정리하려는 것이다. 시트는 알림 켜기 띠(z-index 9999)보다 위(10000)에 둔다 — 띠가 지도 출처와 갱신 시각을 가렸다.
- 갱신 시각은 '몇 초 전' 대신 시:분:초로 보인다. 번역 문구 조합(숫자+단위) 없이 4개 언어에서 같은 모양이 나온다. 마사지사가 멈춰 있어 새 위치가 없으면 보내지 않으므로, 시각이 오래되면 실제로 위치가 오래된 것이다.

## 2026-10-27 — 실시간 위치 빌드 준비
- 안드로이드 versionName 은 1.1.<버전코드> 이고 버전코드는 Play 최신+1 이라 손으로 올리지 않는다. iOS 만 package.json 을 올린다.
- 이번 빌드는 처음으로 위치 권한을 쓰는 안드로이드 빌드다. Play 데이터 보안 양식에 위치 수집이 없으면 검토에서 거절될 수 있으니 제출 전에 고친다.
- PC 에는 Codemagic API 토큰이 없다. 빌드는 codemagic.io 탭의 세션 쿠키로 POST 해서 건다.

## 2026-10-27 — massa bot 제거
- 사장님이 massa bot 이 필요 없다고 결정해 앱·관리자 사본에서 걷어냈다. 서버 쪽은 손대지 않았다(봇은 서버 함수를 쓰지 않았다). 손님-마사지사 채팅이 같은 .bmsg 스타일을 쓰므로 그것은 남겼다.


## 2026-10-27 — 마사지사 「완료」 버튼
- 지금까지 앱 어디에서도 status='completed' 로 바꾸지 않았다(관리자 콘솔만 가능). 마사지사가 「도착」 뒤 직접 끝내게 한다.
- 관리자 완료 처리는 클라이언트에서 status 와 completed_at 만 보낸다. 수수료 행을 만드는 등 추가 작업은 없다. 그래서 같은 두 값을 보낸다.
- 완료 때 서버가 하는 일 — notify_booking_event 가 손님에게 'booking_completed'('서비스가 완료되었습니다. 평가를 남겨주세요') 알림. guard_booking_write 가 마사지사가 보낸 completed_at 을 서버 시각 now() 로 덮는다. 수수료율은 예약 생성 때 이미 얼어 있고(fee_rate), 정산(close_settlement_cycle)·수수료(admin_provider_fees)·대시보드는 status='completed' 와 completed_at 으로 서버에서 센다. 손님 화면의 리뷰·결제 버튼도 status='completed' 를 본다.
- 따라서 SQL 변경은 필요 없다. 이전 상태를 in_progress 로 걸어 두 번 눌러도 한 번만 바뀐다.
## 2026-10-27 — iOS 위치 권한 문구
- '내 주변 테라피스트 검색' 은 더 이상 없다(예약 전 마사지사 위치 비공개). 다만 손님 위치는 아직 두 곳에서 쓴다 — 마사지사와의 거리 표시(askMyPos), 안전 메뉴의 SOS·내 위치 공유. 문구가 실제 용도를 다 말해야 심사에서 문제가 없으므로, 마사지사 이동 중 공유를 앞에 두고 이 둘도 함께 적었다.
## 2026-10-27 — priceMap 제거
- massa bot 제거(dd415c7) 뒤 CACHE.priceMap 을 읽는 코드가 0곳이다(git grep). 로드 때마다 돌던 provider_services 조회와 그 캐시만 지웠다. CACHE.provPrice 는 메뉴 가격에 쓰이므로 남긴다.
## 2026-10-27 — 관리자 위치 보기
- admin.html 에는 Leaflet 로더가 없어서 index.html 의 loadLeaflet(jsdelivr 1.9.4 + SRI)을 그대로 옮겼다. Realtime 은 쓰지 않고 열려 있는 동안 15초마다 다시 읽는다. 닫으면 타이머와 지도를 정리한다.


## 2026-10-27 — 넘겨준 사본 리셋
- 문제: 한 요청을 여러 마사지사에게 보내면(group_id) 한 명이 수락할 때 나머지가 status='cancelled', cancelled_by='system' 으로 남았다. 이 행이 취소 건수·예약 수를 부풀리고 진 마사지사의 받은 신청·이력, 손님 목록에 남았다.
- 결정: 진 사본은 예약이 아니므로 bookings 에서 지우고 booking_superseded 에 그대로 옮겨 둔다(관리자만 읽음). 같은 트랜잭션·같은 잠금 순서(묶음 전체 id 오름차순) 안에서 한다.
- 알림: 진 사본의 booking_new 알림은 지운다(반복 푸시도 같이 멈춤). 손님의 '다른 테라피스트에게도 요청했습니다'(info)는 원본이 질 수 있으므로 수락된 예약으로 옮긴다. 진 마사지사에게 '다른 테라피스트가 먼저 수락했습니다' 알림은 계속 보내되 booking_id 를 비워 없는 예약을 가리키지 않게 한다 — 받은 신청이 말없이 사라지면 마사지사가 혼란스럽다.
- 경쟁: 두 명이 동시에 누르면 늦은 쪽은 잠금을 기다린 뒤 자기 행이 지워진 것을 본다. 그때와, 나중에 옛 화면에서 누를 때 모두 booking_superseded 를 보고 already_taken 으로 답한다. 앱의 오류 매핑(/already_taken|먼저 수락/)은 그대로 맞는다.
- 손님 취소·fanout_stale_bookings 는 진 사본을 만들지 않는다(손님 취소는 한 행씩, fanout 은 requested 만 추가). 바꿀 필요 없다.

## 2026-10-28 — 데일리 푸시 시각·문구 교체
- 시각: 앱마다 12:30~12:50 사이 다른 시각(모아 12:30 KST, VIBI 12:35, KBizV 12:40, massa 12:45 하노이). 이 앱은 VPS crontab '45 14 * * *'(KST) = 하노이 12:45, massa-db 에는 pg_cron 이 없어 다른 massa 작업처럼 crontab.
- 중복 방지: daily_push_runs(run_date=하노이 날짜). 크론이 두 번 돌거나 손으로 다시 불러도 그날은 한 번만 나간다.
- 문구: 요일 분위기(월 시작·금 저녁·주말)에 맞춘 7개, 할인·이벤트·최고/1위 같은 표현은 넣지 않았다. 전체 문구는 채널 프로젝트 data/daily-push-copy.md.

- 2026-10-28 리뷰 유도: 완료 7일 이내·리뷰 없는 예약은 앱을 열 때 리뷰 창을 예약당 한 번 띄움(localStorage massa.revAsked.<id>), 리뷰 쓴 예약은 '리뷰 작성' 버튼 숨김(e17e23d). 당시 완료 3건·리뷰 0건. 죽은 토큰 정리는 send-push 에 이미 있음(404/UNREGISTERED → push_tokens 삭제, 10/28 실패 2건 자동 삭제 확인).

- 2026-10-28 저녁 '오늘의 테라피스트' 푸시: 하노이 18:00 저녁 슬롯에서 손님 기기(테라피스트 본인 계정 제외)에 kind=promo_provider 로, 승인·정지 아님·사진 있음·[TEST] 아님 테라피스트를 날짜로 돌아가며 1명(기준일 10/28). notifications.image_url·provider_id 추가, send-push 가 FCM notification.image·data.provider_id, APNs provider_id 를 실음(iOS 는 확장 기능 없어 글자만). 사진은 원본 2MB PNG 라 저장소 변환 주소 ?width=540&quality=60(약 500~700KB)를 씀. 알림·목록 탭 → openProfile. 동의 항목은 두지 않음(사용자 결정: 가입 때 정보 동의). 한 달(11/28) 뒤 효과 점검. 배포 백업 /root/backups/send-push.index.ts.bak-20261028.

- 2026-10-28 iOS 1.0.22: 알림 사진 확장(NotificationService) — capacitor/ios-nse/(Swift·Info.plist·add_nse.rb), codemagic 이 매 빌드 cap add ios 뒤 xcodeproj 로 타겟 추가·Embed Foundation Extensions·번들 ID app.massa.hanoi.NotificationService 프로파일(--create)·확장 버전=앱 버전. send-push APNs 에 mutable-content + image_url. 로컬 검증 못 함(클라우드에서 rubygems 차단) — 첫 빌드 로그로 확인.

## 2026-10-29 친구 초대 (손님 쿠폰 · 마사지사 적립금) + 마사지사 초대 홍보 푸시

- 계기: 계정 탭 '친구 초대' 가 `alert('… (데모)')` 였다. 사장님 결정 — 손님은 친구의 **첫 완료 예약** 때 초대자에게 100,000₫ 쿠폰,
  마사지사는 초대한 마사지사가 **승인되고 첫 서비스를 완료**하면 100,000₫, 1명당·최대 10명(1,000,000₫) 까지 쌓아 두었다 지급(키핑).
- 표: `referral_codes`(사용자당 6자리, 함수로만), `referrals`(invitee_id 기본키 = 초대자는 하나, rewarded_at = 보상은 한 번),
  `referral_rewards`(마사지사 적립, status pending_payout → paid). 셋 다 RLS, 관리자만 읽는다.
- 막는 것: 자기 코드·서로 초대(ref_self), 두 번째 초대자(ref_already), **가입 24시간 지났거나 예약이 있는 계정**(ref_not_new).
  '링크를 누른 뒤 가입' 을 서버가 직접 알 수 없어서 계정 나이로 판단한다. 앱이 보내는 클릭 시각은 믿을 수 없다.
- 마사지사 초대인지는 **등록 순간 초대자가 승인된 마사지사인가** 로 정한다(kind). 상한을 넘은 11번째부터는 연결만 되고 rewarded_at 만 찍힌다(0원).
- ★ 손님 쿠폰은 보상마다 coupons 행을 하나씩 만든다(`personal=true, is_active=false`, 코드 REF-<초대받은 사람 id>).
  user_coupons 가 (customer_id, coupon_id) 유니크라 공용 쿠폰 하나로는 두 번째 보상을 못 넣는다.
  is_active=false 라서 앱(옛 스토어 빌드 포함)의 '받을 수 있는 쿠폰' 목록과 직접 받기(guard_user_coupon_write)에서 빠진다.
  예약에 붙일 때만 `guard_booking_write` 가 `(c.is_active or c.personal)` 로 통과시킨다 — 이 한 줄은 저장소 파일이 아니라
  운영 함수 본문을 replace 해서 바꿨다(sql/referral.sql 끝의 DO 블록, 옛 본문 백업 /root/backups/referral_before_20261029/).
  관리자 쿠폰 관리 화면에는 초대 쿠폰이 비활성 행으로 보인다.
- ★ 마사지사 보상 가정(사장님 확인 필요): 이 프로젝트의 '정산'은 마사지사가 플랫폼에 **수수료를 내는** 방향(settlement_cycle)이라
  지급 행을 넣을 표가 없다. 그래서 `referral_rewards` 에 pending_payout 으로 쌓고, 지표(/admin) 마사지사 명단의 선입금 칸 아래에
  '초대 보상 대기 N₫' 와 '초대 보상 지급' 버튼(admin_referral_paid → paid)을 붙였다. 선입금 잔액(provider_credit)에 넣으면
  미납 계산에 섞여 들어가므로 일부러 분리했다. 현금으로 줄지 수수료에서 뺄지는 사장님이 정한다.
- 링크는 `https://app.massaviet.com/?ref=코드`. massaviet.com 은 소개 사이트라 코드를 받지 못한다.
  ?ref= 는 가입 전에도 localStorage `massa.ref` 에 보관했다가 refreshSession 뒤 claim_referral 로 한 번 보낸다.
  서버가 거절(hint 있음)하면 지우고 조용히 넘어간다 — 기존 회원이 친구 링크를 눌러도 오류 창이 뜨지 않게.
  스토어 앱으로 설치한 사람은 링크가 앱으로 이어지지 않으므로(딥링크 없음) 초대 화면의 '친구에게 받은 초대 코드' 칸에 직접 넣는다(가입 24시간 안에만 보인다).
- 공유: navigator.share → 클립보드 → 링크 칸을 선택해 두고 '길게 눌러 복사' 안내. 안드로이드 웹뷰는 Web Share 가 없다. 네이티브 플러그인은 추가하지 않았다.
- 마사지사 화면: 예약 탭(받은 신청·내 예약·정산) 옆에 '친구 초대' 칸. 같은 초대 화면이 kind=provider 로 '3/10명 · 300,000₫ 적립 (지급 대기 …)' 을 보인다.
- 알림: referral_reward(쿠폰 도착 → 누르면 쿠폰함), referral_bonus(적립 → 초대 화면). send-push TITLE 에 vi·ko·en.
- 홍보 푸시: `send_provider_invite_push(slot)` — 승인된 마사지사(테스트 제외, 이미 10명 보상 받은 사람 제외)에게 kind invite_promo,
  문구 3개를 날짜·시간대로 돌린다(5개 언어, 그 사람 최근 기기 언어). 실행 기록 daily_push_runs slot prov_noon·prov_evening.
  크론(서버 KST): `30 14 * * *`(하노이 12:30), `0 21 * * *`(하노이 19:00). '(광고)' 표시는 넣지 않았다(파트너에게 보내는 앱 공지).
  손님 데일리 푸시(send_daily_push)에서 승인된 마사지사를 뺐다 → 마사지사는 하루 2번 홍보 푸시만, 손님은 기존 2번만.
- 11번 규칙: 새 표·RPC·알림 종류는 옛 앱이 모른다(옛 앱은 invite_promo 알림을 누르면 알림 목록으로 간다). 서버 먼저 올려도 안전하다.
  앱(index.html)은 웹·스토어 앱 모두 빌드에 들어가므로 **스토어 앱에는 다음 빌드부터** 초대 화면이 보인다. 그 전까지 앱의 '친구 초대' 는 옛 데모 알림이다.
- 시험: `sql/test_referral.sql` (실행법은 파일 첫 줄, 전부 롤백) 24개 PASS. 헤드리스: `emoi-tmp/shot-massa-invite.js`.

## 2026-10-29 호텔·서비스드 아파트 제휴 QR (파트너 수수료 10%)
- 귀속 규칙(최소·견고) — 객실 QR 링크 `https://app.massaviet.com/?p=<코드>` 로 들어오면 앱이 코드와 시각을 기기에 보관(`massa.partner`, 30일)하고,
  로그인돼 있거나 로그인되는 순간 `claim_partner` 로 계정을 그 파트너에 잇는다(`partner_guests`, 서버 시각 linked_at).
  다른 파트너 링크로 다시 들어오면 마지막 것이 이긴다. 이어진 뒤 30일 안에 만든 예약은 들어오는 순간 `partner_bookings` 에 굳힌다(나중에 바뀌지 않음).
  완료되면 손님이 낸 금액(amount_vnd - discount_vnd)의 10%(partners.commission_rate)를 pending_payout 으로 적는다(한 번만).
  ★ 30일 창은 '서버가 연결한 시각'부터다. 가입 전 스캔은 기기 쪽 30일 안에 로그인해야 이어지고, 이어진 순간부터 다시 30일이다. 앱이 보내는 시각은 믿지 않는다.
- ?ref=(친구 초대)와 표·함수·저장 키가 모두 따로다. 한 예약이 둘 다 해당돼도 서로 영향이 없다.
- bookings 에 칸을 더하지 않았다. booking_superseded 가 bookings 열을 그대로 베끼므로 칸을 더하면 넘겨주기(accept_booking)가 깨질 수 있다.
  넘겨준 사본이 지워지면 partner_bookings 행도 CASCADE 로 같이 지워진다.
- 관리자: 지표(/admin) '호텔 · 레지던스 제휴' 카드 — 추가(이름·연락처·코드, 비우면 6자리 자동), 지급 대기·완료, '지급'(admin_partner_paid), '인쇄용 카드', '링크 복사'.
  표 3개는 RLS 켜고 정책 없음(anon·손님 0행), 함수만 is_admin() 검사.
- 인쇄용 카드: `/admin/partner-card.html?code=&name=&size=A5` — QR 은 qrcode-generator@1.4.4(jsdelivr)로 그리고 데이터는 읽지 않는다.
  크롬은 `@page { size: A6 }` 이름을 몰라 Letter 로 찍는다 → 치수(105mm 148mm / 148mm 210mm)로 적었다.
  샘플 PDF 는 `partners/massa-partner-card-DEMO01-A6.pdf`·`-A5.pdf` (DEMO01 은 DB 에 없는 데모 코드, 실제 호텔 이름 없음). 다시 만들 때는 emoi-tmp/shot-massa-partner.js.
- 시험: sql/test_partner.sql (BEGIN…ROLLBACK) PASS 1~16. 운영 적용 전 스키마 백업 /root/backups/partner_before_20261029/public_schema.sql.

## 2026-10-29 스토어 빌드 1.0.23
- 1.0.22 는 이미 READY_FOR_SALE(공개)이어서 1.0.23 으로 올렸다. 이번 빌드에 친구 초대 화면과 ?p= 보관이 실린다.

## 2026-10-29 재예약 푸시 (완료 14일 뒤 '지난번 테라피스트 다시 부르기')
- 규칙: 손님의 가장 최근 완료 예약이 14~21일 전이고, 완료 뒤 새로 만든 예약(상태 무관)이 없고, requested·confirmed·on_the_way·in_progress 예약도 없을 때 한 번 보낸다.
  21일 상한은 크론을 며칠 놓쳐도 따라잡되, 오래된 손님에게 뒤늦게 보내지 않으려는 것이다.
- 손님 조건: 알림 기기가 있다(언어는 가장 최근 기기, 데일리 푸시와 같음). 승인된 마사지사 계정이 아니다. 최근 14일 안에 이 푸시를 받은 적이 없다.
- 테라피스트가 승인·정지 아님·[TEST] 아님이면 제목에 이름, 사진(저장소 변환 주소 ?width=540&quality=60), provider_id 를 싣는다(사진이 없으면 이름·프로필만).
  아니면 사진 없는 일반 문구('다시 예약해 보세요'). kind 는 둘 다 rebook.
- 예약당 한 번: rebook_push_log(booking_id 기본키, RLS 켜고 정책 없음, anon·authenticated 권한 회수). 알림 행의 booking_id 로 판단하지 않은 이유는 FK 가 SET NULL 이라 지워지면 다시 나가기 때문이다.
- 시각: VPS crontab `0 13 * * *`(KST) = 하노이 11:00. 밤에는 보내지 않는다. 같은 날 점심(12:45)·저녁(18:00) 데일리 푸시와 겹칠 수 있으나 '14일에 한 번' 으로 단순하게 두었다(지시).
- 수신 동의: 스키마에 수신 거부 칸은 없다. profiles.marketing_agreed_at 은 동의 시각이고 125명 중 2명만 있다. 데일리 푸시도 이 칸을 보지 않는다(10-28 사용자 결정 '가입 때 정보 동의').
  그래서 재예약 푸시도 보지 않는다. 동의자에게만 보내려면 send_rebook_push 의 u CTE 에 `marketing_agreed_at is not null` 한 줄을 더하면 된다.
- 알림 문구는 DB 가 그 사람 언어로 넣고, send-push 는 TITLE 에 없는 kind 의 title·body·image_url·provider_id 를 그대로 싣는다 → send-push 수정 없음. 메일 대체 대상도 아니다.
- 앱: 푸시 누르기(openPushTap)와 알림 목록(tapNoti) 모두 rebook+provider_id → openProfile. 일반 문구(provider_id 없음)는 푸시는 알림 목록, 목록에서는 동작 없음(notice 와 같음).
  제목에 테라피스트 이름이 들어가므로 알림 목록의 title·body 를 rEsc 로 감쌌다(promo_provider 본문에도 이름이 들어가고 있었다).
- 11번 규칙: 새 표·새 함수·새 kind 는 옛 앱이 모른다. 옛 스토어 앱은 rebook 푸시를 누르면 알림 목록으로 가고, 목록에서 눌러도 아무 일이 없다. 그래서 서버 먼저 올려도 깨지는 것은 없다.
  1.0.23 은 이미 제출돼 있으므로 스토어 앱에는 다음 빌드(1.0.24~)부터 프로필 열기가 실린다. 웹(app.massaviet.com)은 바로 적용됐다. 웹 푸시(sw.js)는 원래 앱 창만 연다.
- 첫 대상: 운영 완료 예약 3건 — 10/24·10/26·10/27 완료. 14일이 '지나야' 하므로 실제로는 11/8·11/10·11/11 11:00 실행에 걸린다. 10/24 손님(MS-261022-1408)은 기기가 0대라 기기를 등록하지 않으면 받지 않는다.
- 시험: sql/test_rebook_push.sql (실행법 첫 줄, 전부 롤백) PASS 1~8. 헤드리스: emoi-tmp/shot-massa-rebook.js <provider_id> <이름> — 라이브에서 tapNoti('rebook', id) 가 프로필을 연다.
- 백업: /root/backups/rebook_before_20261029/ (public 스키마·crontab·적용한 SQL).
- 커밋할 때 다른 에이전트의 작업 중 index.html 변경(딥링크 onNativeLink 등)이 같은 파일에 있었다. HEAD 본에 내 네 줄만 적용해 스테이징했다(git update-index --cacheinfo). 그 변경은 작업 트리에 그대로 남아 있다.

## 2026-10-29 공유 링크를 앱이 바로 열기 (App Links · Universal Links)
- 받는 주소는 `https://app.massaviet.com/` 경로 "/" 하나뿐이다. 친구 초대(?ref=)·호텔 QR(?p=)이 모두 "/" 에 붙어 있고, 이미 인쇄된 QR 카드도 그 주소라 경로를 바꿀 수 없다.
  reset.html·pay-return.html·privacy.html 은 브라우저에 남아야 하므로 "/*" 로 넓히지 않았다.
- 앱 안 처리 — native.js 가 https 주소를 받으면 쿼리만 `onNativeLink` 로 넘기고, index.html 이 웹과 똑같이 localStorage 에 보관한다. 로그인돼 있으면 바로 claim_referral·claim_partner 를 부른다. 보관은 여러 번 와도 결과가 같아 appUrlOpen·getLaunchUrl 이 둘 다 와도 괜찮다.
- 설치 후 첫 실행(지연 딥링크)은 하지 않았다. 링크를 누른 뒤 스토어에서 설치한 친구는 초대 화면의 「친구에게 받은 초대 코드」 칸에 직접 넣는다(가입 24시간 안). 호텔 QR 은 앱 설치 전 웹에서 열리면 웹 저장소에만 남아 앱으로 넘어가지 않는다.
- 한계 — 안드로이드는 쿼리로 거를 수 없어서, 웹에서 소셜 로그인 후 `/?code=` 로 돌아오는 주소도 앱이 가로챌 수 있다. 그때 앱에는 PKCE 열쇠가 없어 로그인이 이어지지 않으니 앱에서 다시 로그인하면 된다.
- Caddy 는 확장자 없는 파일에 형식을 붙이지 않아 `@aasa path /.well-known/apple-app-site-association` → `Content-Type application/json` 을 넣었다. 운영 Caddyfile 에는 이미 들어 있고 배포 스크립트 템플릿에도 같은 줄이 있다.
- iOS 서명 — Associated Domains 는 App ID 기능이라 Codemagic 서명 단계에서 `app-store-connect bundle-ids enable-capabilities <id> --capability "Associated Domains"` 로 켠다. 켜면 옛 프로파일은 무효가 되고 `--create` 가 새로 만든다. 받은 프로파일에 associated-domains 가 없으면 빌드를 멈추게 했다.
- 검증 — 공개 주소 200·JSON, Google Digital Asset Links API 지문 2개, Apple CDN 200 (2026-10-29).

## 2026-10-29 마사지사 초대 페이백 배너와 지급 방향

- 홈 네 번째 배너 "마사지사 초대하고 100,000₫ 페이백"(0c24dbf). 승인된 마사지사·관리자에게만 보인다(paintInviteBanner).
  손님이 초대하면 보상이 쿠폰이라, 손님에게 보이면 지킬 수 없는 약속이 된다. 그래서 '쿠폰' 표현도 쓰지 않는다.
- 보상 규칙은 sql/referral.sql 그대로 — 초대한 마사지사가 승인되고 첫 서비스를 완료하면 referral_rewards 에 100,000₫ pending_payout(1인 10명·1,000,000₫ 상한).
- 지급 방향(사용자 결정): 지금은 '적립'만 한다. 마사지사가 많아지면 선금 방식을 연다 — 마사지사가 선금을 입금하고, 예약·승인 때마다 수수료가 선금에서 차감된다. 쌓인 페이백은 그 선금 잔액에 더해 준다.
- 차감 시작 시점: 창립 혜택 '첫 20건 수수료 0%'(fee_rate_of, checklist 92)가 끝난 뒤부터. 20건 동안은 차감할 수수료가 없으므로 페이백도 그때부터 쓰인다.
- 아직 만들지 않은 것: 선금 입금·잔액·차감 장부, pending_payout → 선금 잔액 반영. 열 때는 이 메모와 sql/referral.sql·fee_rate_of 를 함께 본다.

## 2026-10-29 다른 성(省) 예약 차단 — place_city

- 증상: 떤닌(Bến Lức) 호텔 손님이 호찌민 테라피스트(Huỳnh như)에게 계속 요청을 넣었다(MS-261028-9392, MS-261029-7058).
- 원인 1: 그 테라피스트는 좌표·동(ward)이 없어서 거리를 호찌민 중심에서 쟀다. 27.4km 로 50km 기준 안이다.
- 원인 2: bookings.city_code 는 예약 뒤 vps-booking-region.py 가 채운다. 그래서 트리거의 other_province 검사가 예약 순간에는 한 번도 걸리지 않았다.
- 결정: places-search 가 장소 상세를 줄 때 addressComponents 의 성 이름(베트남어)을 regions level=1 과 맞춰 place_city(place_id → city_code)에 적는다. guard_booking_distance 가 city_code 가 비어 있으면 place_city 에서 채운 뒤 기존 다른 성 검사를 한다.
- 이유: 거리 기준을 줄이면(20km) 동이 없는 테라피스트가 같은 성 안의 정상 예약도 못 받는다. 성 비교는 거리와 상관없이 정확하다.
- far_block_km 는 50 그대로 둔다(동 없는 테라피스트를 성 중심에서 재기 때문에 30→50 으로 올렸던 것).
- 성을 못 알아내면(구글 응답 실패 등) 예전처럼 거리 검사만 한다. 장소 응답은 실패시키지 않는다.
- 검증: Bến Lức place_id + Huỳnh như → '예약 지역과 테라피스트의 활동 지역이 다릅니다.' 로 차단. 하노이 예약 2건 복제 → 통과.
- 남은 일: 테라피스트 동(ward) 미설정자 정리, 화면에서 다른 성 테라피스트를 미리 숨기는 것은 별도.

## 2026-10-29 거절 후 같은 마사지사 재예약 24시간 차단

- 요청: 마사지사가 거절했으면 그 손님이 추가로 예약하지 못하게, "마사지사가 요청을 거절하였습니다." 창을 띄운다.
- 실제 사례: 오늘 한 손님이 같은 마사지사에게 두 번 거절당했다(MS-261029-6165, 5528).
- 결정: 같은 손님 → 같은 마사지사만, 마지막 거절(bookings.rejected_at)로부터 24시간 막는다(사용자 선택). 다른 마사지사 예약은 그대로 된다.
- 구현: trigger guard_rejected_rebook(BEFORE INSERT). 화면은 이 오류면 alert 후 홈으로 보낸다. '지금 받기' 동시 요청 묶음에서는 거절한 마사지사를 미리 뺀다(한 명 때문에 묶음 전체가 막히지 않게). 서버 자동 전달은 건별 예외 처리라 영향 없다.
- Huỳnh như: providers.lat 은 provider_private 로 옮겨질 뿐 거리 계산(provider_point)에 안 쓰인다. 그래서 regions 에 hcmc.tan-my(Tân Mỹ, 푸미흥)를 추가하고 ward_codes 로 지정했다. 이제 거리는 푸미흥 중심에서 잰다.

## 2026-10-30 안드로이드 웹푸시 문구 언어

- 결정: 웹푸시 문구 언어는 프로필 국적으로 정한다. 국적이 없거나 로그아웃 상태면 베트남어(기본).
- 매핑: 한국 → ko, 베트남 → vi, 일본 → ja, 중국·대만·홍콩·마카오 → zh, 그 밖의 나라 → en(앱이 지원하는 언어가 vi·ko·en·zh·ja 다섯뿐이라).
- 방식: 웹푸시는 본문을 비워 보내므로 서비스 워커가 수신자를 모른다. 앱이 로그인·국적 저장 때 `savePushLang()` 로 `massa-pref` 캐시의 `push-lang` 에 언어를 적고, sw.js 가 푸시를 받을 때 읽는다. 새 워커 활성화 때 `massa-pref` 는 지우지 않는다.
- 처음에는 휴대폰 언어(navigator.language)로 했다가(3f7c66d) 사용자 요청으로 국적 기준으로 바꿨다(30c2878).
- 한계: 앱을 한 번 열어야 언어가 저장된다. 그 전에는 베트남어로 뜬다. iOS(APNs)는 본문이 실려 오므로 해당 없음.


## 2026-10-31 지난 예약 자동 정리 + 06시 메일 집계
사용자 요청: 매일 하노이 00시에 마사지사가 수락하지 않은 요청은 취소, 수락한 건 완료 처리해 건수를 제대로 세고, 요청·수락·취소 건수를 06시 메일에 넣는다. 지금은 마사지사 제재보다 인력 확보가 우선이다.

현황 (운영 DB 읽기 전용 조회)
- bookings.status enum: requested, confirmed, on_the_way, in_progress, completed, cancelled, no_show. '수락' = confirmed(accepted_at 기록).
- 손님 1건 신청이 팬아웃으로 여러 행(group_id)이 된다. 10/31 기준 지난 requested 22행 = 신청 7건(손님 2명), 지난 confirmed 1건.
- 06시 메일은 VPS /root/signup_report.sh(크론 0 6 * * * KST, Resend)다. 저장소 사본은 채널/ops/signup_report.sh 인데 서버본(스코어카드 추가, 10-29)이 더 새것이다. 서버본으로 맞춘 뒤 고친다.
- VPS 시각대는 Asia/Seoul. 하노이 00:00 = 크론 0 2 * * *.

결정과 근거
- 기준 시각: 하노이 '오늘 00:00' 이전에 잡힌 예약(scheduled_at). 요청일이 아니라 약속 시각이다 — 내일 예약을 오늘 밤에 취소하면 안 되므로.
- requested → cancelled, cancelled_by = 'expired', cancel_reason = '시간 경과 자동 취소'. 'system' 은 팬아웃 '다른 마사지사가 먼저 수락' 알림에 쓰이므로 피했다.
- 마사지사 제재 없음: 마사지사 제재(apply_provider_penalty)는 rejected_at 만 센다. 자동 취소는 rejected_at 을 찍지 않으므로 영향 없다.
- 손님 제재 제외: refresh_customer_penalty 는 '예약 1시간 이내·이후 취소'를 cancelled_by 와 무관하게 센다. 약속 시각이 지난 뒤 자동 취소하면 손님이 임박 취소로 잡혀 5회면 7일 예약 제한이 걸린다. 그래서 cancelled_by = 'expired' 는 세지 않도록 그 함수의 조건 한 줄만 고친다.
- 알림 없음: 기존 흐름대로면 손님에게 '신청이 취소되었습니다.' 가 하노이 자정에 행(팬아웃)마다 여러 번 간다. 이미 지난 약속이라 알릴 실익이 없어 'expired' 는 알림을 만들지 않는다(notify_booking_event 에 분기 하나).
- 함수 수정은 운영의 현재 정의를 읽어 그 안의 한 줄을 replace 해서 다시 만든다. 저장소에 함수 전체 사본이 없고, 사본을 옮겨 적다 다른 줄이 바뀌는 위험을 없애려는 것. 바꿀 줄을 못 찾으면 예외로 멈춘다.
- confirmed → completed 는 이번에 하지 않는다(보류). 완료 트리거가 친구 초대 보상 쿠폰 100,000₫ 발급, 마사지사 초대 적립, 파트너 수수료 pending_payout, admin_provider_fees 의 완료 건수(수수료 대상), 손님 '평가를 남겨주세요' 푸시를 일으킨다. 실제로 서비스를 했는지 모르는 건까지 돈이 움직이므로 사용자 결정이 필요하다. 대신 06시 메일에 '지난 확정 미완료' 건수를 보여 준다.
- 06시 메일 집계(하노이 어제 하루, 메일은 하노이 04:00 에 나감): 요청(신청 단위, group 기준) · 수락 · 완료 · 손님 취소 · 자동 취소(만료) · 지난 확정 미완료(현재).

테스트: 운영 public·auth 스키마를 pg_dump --schema-only 로 받아 로컬 PostgreSQL 16 에 재현하고 sql/test_auto_expire_bookings.sql 9개 PASS(자동 취소 2건·대상 외 유지·알림 0·마사지사 거절 기록 없음·두 번째 실행 0건·손님 제재 미반영·손님 임박 취소는 그대로 셈·다른 취소 알림 유지·앱 사용자 호출 불가). 마이그레이션 두 번 적용도 안전.
dry-run(10/31 12:40 KST 운영 SELECT): 오늘 밤 00시(하노이) 자동 취소 대상 requested 22행 = 신청 7건(손님 2명), 결제된 건 0. 지난 confirmed 1건(자동 완료 보류라 그대로 남음).
06시 메일 미리 보기(같은 시각, 하노이 어제 10/30): 요청 6 · 수락 1 · 완료 0 · 손님 취소 2 · 자동 취소 0 · 지난 확정 미완료 1.

### 운영 적용 순서 (사용자 승인 후)
1. 백업: `docker exec massa-db pg_dump -U postgres -Fc postgres > /root/backups/massa-pre-expire-$(date +%Y%m%d%H%M).dump`
2. 시험: sql/auto_expire_bookings.sql 을 /root 에 올려 `begin; \i ...; select count(*) from bookings where status='requested' and scheduled_at < date_trunc('day', now() at time zone 'Asia/Ho_Chi_Minh') at time zone 'Asia/Ho_Chi_Minh'; rollback;` 로 오류 없는지 확인.
3. 적용: `docker exec -i massa-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 -1 < auto_expire_bookings.sql` (함수 2개 수정 + expire_stale_bookings 생성). PostgREST 재시작은 필요 없다(앱이 부르는 함수 시그니처 변화 없음).
4. 크론: scripts/massa_expire.sh 를 /root/massa_expire.sh 로 올리고 chmod +x, crontab 에 `0 2 * * * /bin/sh /root/massa_expire.sh` 추가(서버 KST 02:00 = 하노이 00:00). 로그 /var/log/massa_expire.log.
5. 메일: 채널/ops/signup_report.sh 를 /root/signup_report.sh 로 올린다(서버 사본은 /root/backups/signup_report.sh.bak-<날짜> 로 먼저 복사). 확인은 `bash /root/signup_report.sh --dry` 에 'massa 예약' 단락이 나오는지.
6. 첫 실행 다음 날 06시 메일과 /var/log/massa_expire.log 의 expired 건수를 대조.

### 자동 완료 추가와 운영 적용 (2026-10-31 12:50~13:05 KST, 사용자 승인)
- 사용자 결정: 마사지사가 수락했으면 완료로 본다. complete_stale_bookings() 추가 — confirmed·on_the_way·in_progress 중 '약속 시각 + 서비스 시간(services.duration_min)'이 하노이 오늘 00:00 이전인 것을 status='completed', completed_at=now() 로 바꾼다. 기존 완료 트리거(초대 보상 쿠폰·마사지사 적립·파트너 수수료·booking_completed 후기 알림)가 그대로 돈다.
- 후기 알림 시각: notifications 는 insert 즉시 kick_send_push 로 나가고, claim_unpushed_notifications 의 next_push_at 은 booking_new·notice 반복용이라 booking_completed 를 아침으로 미룰 기존 수단이 없다. 그래서 자동 완료 손님에게 '평가를 남겨주세요' 푸시가 하노이 00시에 간다(새 체계는 만들지 않음).
- 테스트 15/15 PASS(로컬 재현 DB, 자동 완료 5개 추가: 건수·completed_at·끝나지 않은 예약 제외·완료 트리거 알림·재실행 0·앱 사용자 호출 거부).
- 운영: 백업 /root/backups/massa-pre-expire-202610311254.dump → 트랜잭션 시험(취소 22행·완료 1건·완료 알림 1건) 후 rollback 확인 → 실제 적용(함수 2개 생성, refresh_customer_penalty·notify_booking_event 수정) → /root/massa_expire.sh 설치, crontab '0 2 * * * /bin/sh /root/massa_expire.sh'(백업 /root/backups/crontab.bak-*) → /root/signup_report.sh 교체(백업 /root/backups/signup_report.sh.bak-*), --dry 로 'massa 예약' 단락 확인(메일 발송 안 함).
- 06시 메일의 자동 완료 건수는 /var/log/massa_expire.log 오늘 줄의 completed=N 을 읽는다. 첫 실행은 11/1 하노이 00:00(서버 02:00).

## 2026-10-31 후기 요청 푸시를 예약 시각 + 3시간 뒤로 (사용자 요청, 운영 미적용)
사용자: "손님에게 후기 요청은 본인이 예약한 시간 이후 + 3시간 뒤에 푸시가 오도록." 추가 지시: 베트남 시간 08:00~22:00 사이에만 보내고, 밖이면 다음 08:00 이후 첫 실행 때 보낸다. massa 는 베트남 전역 서비스라 문서·문구에 '하노이 시각' 대신 '베트남 시간'을 쓴다.

**발송 경로(조사)**
- 후기 요청은 따로 있는 게 아니라 완료 알림이다. notify_booking_event() 가 status→completed 때 notifications 에 kind='booking_completed', 제목 '서비스가 완료되었습니다. 평가를 남겨주세요' 를 넣는다.
- notifications insert → trg_kick_send_push 가 send-push 함수를 깨우고, 1분 크론 /root/massa_push.sh 도 send-push 를 부른다. send-push 는 claim_unpushed_notifications() 가 돌려준 행만 보낸다(functions/send-push/index.ts 293행).
- claim 의 next_push_at 은 booking_new 30초 반복·공지 기기 대기용으로 이미 있는 컬럼이다. 그래서 새 크론·새 컬럼 없이 이 컬럼으로 미룰 수 있다(앞 작업 메모의 '미룰 수단 없음'은 이 컬럼을 완료 알림에 못 쓴다는 뜻이었고, claim 에 조건을 하나 더하면 쓸 수 있다).

**결정 (sql/review_push_delay.sql)**
- 완료 알림 행은 완료 때 그대로 만든다(앱 알림함에는 바로 보인다). next_push_at = greatest(now(), 예약 시각 + 3h).
- claim (a) '처음 보내는 것'에서 next_push_at 이 정해진 행은 뺀다. 지금 운영에서 next_push_at 을 넣고 insert 하는 곳은 없다(덤프 grep).
- claim (d) 새 갈래: booking_completed · 아직 안 보냄 · next_push_at 도래 · review_push_window_open(now()) · 만든 지 3일 이내 · 그 예약에 후기가 없을 때.
- review_push_window_open(ts): 베트남 시간 08:00 이상 22:00 미만이면 true. 테스트에서 밤·낮을 바꿔 보려고 함수로 뺐다. 앱 사용자 실행 권한 없음.
- 백필 없음: 운영의 booking_completed 7건은 전부 pushed_at 이 있어 다시 나가지 않는다(10/31 13:30 SELECT).
- 결과: 자동 완료(베트남 시간 00:00)된 예약은 예약 시각+3h 가 이미 지나 있어 next_push_at=00:00 이 되고, 발송 시간 밖이라 그날 08:00 이후 첫 실행(1분 이내)에 나간다. 마사지사가 앱에서 직접 완료하면 예약 시각+3h(그때가 밤이면 다음 08:00)에 나간다.

**테스트** sql/test_review_push_delay.sql, 운영 public·auth 스키마 덤프(10/31 13:25)로 만든 로컬 PostgreSQL 16 재현 DB. 8/8 PASS — 시간 경계(23:30·03:00·07:59·22:00 닫힘, 08:00·12:00·21:59 열림), 완료 즉시 미발송·+3h 시각 설정, 밤 보류(공지는 그대로 나감), 낮에 도래한 1건만 발송·+3h 전 대기·후기 쓴 건 제외, 재실행 중복 없음, +3h 도래 후 발송, 앱 사용자 claim·시간 함수 호출 거부. 두 함수 본문을 운영 정의와 diff 해 의도한 줄만 바뀐 것을 확인.

**운영 적용 순서 (사용자 승인 후)**
1. 백업: `docker exec massa-db pg_dump -U postgres -Fc postgres > /root/backups/massa-pre-reviewpush-$(date +%Y%m%d%H%M).dump`
2. 적용 직전 diff: 운영 `pg_get_functiondef('public.notify_booking_event')`·`('public.claim_unpushed_notifications')` 를 이 파일과 비교해 이번 변경 외 차이가 없는지 확인(그사이 다른 변경이 있으면 이 파일을 맞춘 뒤 적용).
3. 트랜잭션 시험: `begin; \i review_push_delay.sql; select pg_get_functiondef(...); rollback;`
4. 실제 적용: `psql -v ON_ERROR_STOP=1 -1 -f review_push_delay.sql` (크론·send-push 변경 없음).
5. 확인: 다음 완료 건의 notifications.next_push_at 이 예약 시각+3h 인지, 08:00 이후 pushed_at 이 찍히는지(/var/log/massa_push.log).
- 적용 직후 바로 나갈 후기 요청: 0건(미발송 booking_completed 0). 오늘 밤 00:00 자동 완료 예정 1건(10/30 13:40 예약)은 적용하면 11/1 08:00 이후에, 적용 안 하면 00:00 직후에 나간다.

### 후기 요청 푸시 지연 운영 적용 (2026-10-31 13:29~13:40 KST, 사용자 승인 "응 적용해")
- 백업 `/root/backups/massa-pre-reviewpush-202610311329.dump` (1.0MB).
- 적용 직전 비교: 운영 notify_booking_event·claim_unpushed_notifications 와 sql/review_push_delay.sql 의 차이는 키워드 대소문자와 의도한 변경(완료 알림 next_push_at, claim (a) 조건·(d) 갈래)뿐이었다.
- 트랜잭션 시험 후 rollback → 함수가 원래대로인 것 확인 → `psql -1 -f` 로 적용.
- 확인: review_push_window_open 생성, claim 에 (d) 반영, notify 에 next_push_at 반영. 베트남 시간 11:31 window=true, 23:30 false, 08:00 true. 미발송 후기 요청 0건. claim 을 트랜잭션 안에서 불러 오류 없음(0행, rollback). massa_push.log 는 claimed 0 이면 남기지 않으므로 적용 뒤 새 줄이 없는 것이 정상이며 오류 줄도 없다.
- 오늘 밤 베트남 시간 00:00 자동 완료 예정 1건(10/30 13:40 예약)의 후기 요청은 11/1 베트남 시간 08:00 이후 첫 1분 실행 때 나간다.
- VPS 에 남긴 작업 파일: /root/massa-rp/, /root/massa_rp_*.sh, /root/massa_review_push_delay.sql (정리는 사용자 결정).

## 2026-11-05 하노이 한정 문구 → 베트남 전역

- 바꾼 곳: manifest.webmanifest·index.html 메타 설명("현재 하노이에서 운영" → "베트남 전역에서 운영"), admin.html 메타, 파트너 인쇄 카드 태그(Massage · Việt Nam), store-assets vi-VN·ko-KR 초안. 커밋 d24dd1c·48fe3bb, push 후 vps-deploy-app.sh·vps-deploy-massaviet.sh 실행.
- 남겨 둔 것: 앱 '매장 방문' 안내(실제 매장 목록이 하노이라 사실대로 둠), 위치 기본값 '하노이', 입력 예시(예: 하노이 스파·Lotte Hotel Hanoi).
- vps-deploy-massaviet.sh 의 grep -q "출장 마사지" index.html 검사가 실패해 스크립트가 그 지점에서 멈췄다. 파일 교체는 이미 끝난 뒤라 사이트는 정상(새 파일 확인). Caddy reload·상태 출력만 건너뜀. 검사 문구가 지금 site/index.html 과 맞는지 다음에 확인할 것.
- Play 기본 등록정보(ko-KR) 전체 설명 2줄 수정 → 검토 제출(11/5). Play 등록정보 언어는 ko-KR 하나뿐, vi-VN 미추가.
- App Store 프로모션 텍스트는 Browser 1 에 App Store Connect 로그인이 없어 못 바꿈 — 문구는 store-assets/ko-KR-appstore-등록정보.md.
## 2026-11-05 수락 → 자동 완료 상태 확인 (사용자: '예약 수락하면 자동으로 완료 처리해')
- 이미 10/31 사용자 승인으로 운영 적용돼 있었다(위 '자동 완료 추가와 운영 적용', '후기 요청 푸시 지연 운영 적용'). checklist 의 EX-5·EX-6·RP-4 만 갱신이 빠져 있었다.
- 확인(읽기 전용): crontab '0 2 * * * /bin/sh /root/massa_expire.sh', /var/log/massa_expire.log 11/01 expired=22 completed=1, 11/02 12/1, 11/03 11/0, 11/04 14/0, 11/05 0/0. 함수 complete_stale_bookings·expire_stale_bookings·review_push_window_open 존재. 완료 3건(11/01 00:00 자동, 11/01 20:38 앱, 11/02 00:00 자동)의 후기 알림은 모두 베트남 시간 08:00 에 발송. 오늘 밤 자동 완료 대상 0건.
- 새 코드·운영 변경 없음.
- 2026-11-05 iOS 1.0.25(빌드 66) 심사 제출, WAITING_FOR_REVIEW 확인(reviewSubmission 627e13cf). ko·vi 설명의 하노이 한정 문구 2줄씩을 베트남 전역으로 교체(en 현지화 없음). vi 키워드에 'Việt Nam' 추가, 100자 제한 때문에 'trị liệu' 제거(98자). 새 기능 문구는 서비스 지역 변경 한 문장.

## 2026-11-13 마사지사 등록 점검 (회원 목록 전화 '-')
- 원인: 마사지사 번호는 provider_kyc.contact 에만 저장된다(providers.phone 은 strip_provider_phone 트리거가 비운다). admin_member_list 는 profiles.phone 만 읽어서 마사지사 전화가 '-' 로 보였다. 데이터는 빠진 것이 없었다(승인 38명 모두 연락처 있음).
- 수정: admin_member_list 가 전화는 profiles.phone → provider_kyc.contact, 이름은 profiles.full_name → providers.display_name 순으로 채운다. 검색도 두 값을 본다. 커밋 c52a981.
- 함께 발견: delete_my_account 가 providers 를 남겨 둬서, 계정을 지운 마사지사(Thanh hà, Luccie)가 계속 노출됐다. Thanh hà 앞으로 들어온 예약 8건이 모두 '시간 경과 자동 취소'. 함수가 삭제 전에 is_active=false 로 내리도록 고치고, 두 명은 sql/orphan_providers_off.sql 로 비활성화했다(지우지 않음). 커밋 e5c4fb5.
- 롤백본: 직전 함수 정의는 커밋 8ebca39 의 같은 파일 두 개.
- 남은 확인(사장님 판단): Kun 은 9월 등록이라 계좌·신분증 없이 승인·노출 중. Thảo·Thanhtruc 은 승인됐지만 꺼져 있음(본인이 끈 것으로 보임). hoàng hoà 신청서 번호 09821515859 는 한 자리 많음(프로필 번호 0982515859 가 목록에 먼저 보임).
## 2026-11-13 도시별 소개 페이지
- 도시 페이지는 빌드 때 DB(providers)에서 승인·활성 마사지사 수를 세어 3명 이상인 도시만 만든다(city_content.MIN_ACTIVE). 지금은 하노이 9·호찌민 8·다낭 6·나짱(khanhhoa) 5. 마사지사가 없는 도시 페이지는 손님을 헛걸음시키므로 만들지 않는다.
- 동네 이름은 예시로만 적고 "방문 가능 여부는 앱에서 주소를 넣으면 알려 준다"고 붙였다. 특정 동네 방문을 약속하지 않는다.
- 마사지사 수 같은 숫자는 페이지에 넣지 않았다. 정적 페이지라 금방 틀려진다.
## 2026-11-14 22:00 애드센스 '가치가 별로 없는 콘텐츠' 반려 대응
- 반려: massaviet.com 11/10, moahagwon.com 11/1 02:31 (모아학원 쪽 noindex·칼럼 보강은 같은 날 17:44 이후라 반려 뒤에 한 것).
- massaviet.com 에 이용 팁 글 6편 x 3개 언어 = 18쪽 추가 (/tips/, site-src/guide_content.py). 홈·서비스·이용 안내 아래 목록, sitemap 96 URL. 커밋 b9123fe(amend), 배포·200 확인.
- 사실 맞춤: 검증은 '신분증 신원 확인 + 관리자 승인', 자격증까지 본 사람은 '자격 확인' 표시. 경력 확인은 하지 않으므로 쓰지 않았다. 현금 잔돈 문구는 앱 밖 현금거래 금지 문구와 헷갈려 뺐다.
- 재검토 요청 버튼은 자동 승인이 막혀 사장님이 직접 누른다. massaviet.com 은 1~2주 색인 반영 후 요청.
- 남은 의심 요인: 콘텐츠 페이지마다 뜨는 '창립 멤버 모집' 팝업이 본문을 가린다 — 애드센스가 방해 요소로 볼 수 있다.
- 11/14 22:08 사장님 결정: moahagwon.com 재검토 요청 완료(직접). massaviet.com 팝업은 유지 — 애드센스가 문제 삼으면 그때 수정.

## 2026-11-15 관리자 지표 요약 카드 기준 변경
- 요약 카드 4개(유입·예약·매칭율·수수료)는 탭의 현재 한 칸(오늘·이번 주·이번 달·올해)을 바로 앞 칸과 비교한다. 사용자가 일간 탭에서 14일 합계를 오늘 숫자로 읽은 일이 계기.
- 작은 그래프·수익 차트·유입 차트는 기간 흐름(14일/12주/12개월/5년) 그대로, 매칭 도넛과 수익 설명 문구는 기간 합계(d.sum).
- 완료 수는 complete_stale_bookings 가 하노이 00시에 수락된 지난 예약을 자동 완료한 것이 포함됨(실제 시술 확인 아님).

## 2026-11-15 스토어 설치 수 연동
- store_installs(day, store, installs) 표. Play: /root/play/play_installs.py (05:40, 통계 버킷 overview CSV 의 Daily User Installs, 서비스 계정 emoi-217@emoi-7a2be, 키 /root/play/sa.json). iOS: /root/play/apple_installs.py (05:45, App Store Connect 판매 보고서 일별 SUMMARY, massa Apple ID 6804698319, 제품 유형 1/1F/1T 첫 다운로드만, 키 massa-installs 84N3CXLQGH 판매 및 보고 권한, /root/play/apple.p8).
- 지표 유입 카드의 신규 기기를 스토어 설치(Play+iOS)로 교체, 스토어별 집계 날짜를 같이 표시. Play 는 약 5~6일, iOS 는 약 2일 늦다. iOS 는 10월 1일부터 백필.

## 2026-11-15 앱 하단 배너 광고 (1.0.27)
- 노출 위치: 손님의 예약 내역·계정 탭만. 예약 흐름과 관리사(provider) 계정에는 없음. index.html render() 에서 MassaNative.adScreen(true/false).
- @capacitor-community/admob ^8.3.0. iOS 는 첫 노출 때 ATT → UMP 동의 → initialize. 배너 높이만큼 .phone 높이를 줄임(fitPhone).
- AdMob 앱: Android ~9116486730 / iOS ~1868552104, 배너 massa_bookings_banner(/4410954964)·_ios(/8158628282). app-ads.txt 는 massaviet.com 에 배포. AdMob 앱 승인은 app-ads.txt 확인 대기.
- 스토어 신고: Play 광고 예·광고 ID 예(광고 또는 마케팅)·데이터 보안 기기 ID 수집+공유. Apple 개인정보 라벨에 기기 ID·광고 데이터·제품 상호 작용·대략적인 위치(타사 광고, 신원 미연결, 추적 예), 충돌·실적 데이터(분석, 미연결, 추적 아니요) 추가·게시.
- Codemagic 빌드 iOS 1.0.27(69) TestFlight 제출 준비 완료, Android 1.0.27 프로덕션 초안. 심사 제출은 사용자 확인 후.

## 2026-11-15 마사지사 첫 사진 AI 유니폼 변환 — Gemini 크레딧 소진
- 원인: uniform-transform(Gemini gemini-2.5-flash-image) 호출이 402 RESOURCE_EXHAUSTED "prepayment credits are depleted". 10/30 이후 변환 성공 0건 — 마사지사 43명 중 24명이 원본 사진 그대로(가입 화면은 실패하면 원본 유지).
- 조치: scripts/uniform_backfill.py (VPS /root/massa/uniform_backfill.py, 크론 매시 17분, 로그 /var/log/massa_uniform.log). 첫 사진이 _uniform.png 가 아닌 마사지사를 찾아 함수로 변환 → photo_urls[1](과 같으면 photo_url)을 <원본>_uniform.png 로 교체. 402 를 받으면 바로 멈춤. 원본 파일은 저장소에 남는다.
- 남은 일: 사용자가 AI Studio 에서 Gemini 선불 크레딧 충전(24장 ≈ $1). 충전 뒤 다음 정시 17분에 자동으로 바뀐다.
- (19:05) 사용자 지시로 유니폼 로고 글자를 "mㅏssㅏ" → "massa" 로 변경. VPS uniform-transform/index.ts 만 해당(앱 index.html·admin.html 의 UNIFORM_PROMPT 는 이미 "massa"). 백업 index.ts.bak-<시각>, massa-edge-functions 재시작 후 호출 정상(없는 파일 400). 이미 바뀐 19명 사진은 "mㅏssㅏ" 로고 그대로. Higgsfield 는 무료 플랜·크레딧 0 이라 대안이 안 됨.
- (11/15 밤) Gemini 웹(Pro 구독) 수작업 파이프라인으로 미변환 24장 전부 변환 완료. 프롬프트 핵심: "Clothing swap only… keep the head exactly… do not add glasses or jewelry" + 얼굴 없는 유니폼 참조(ref_uniform.png). 결과는 얼굴 비교 이미지로 한 장씩 확인 후 uniform_put.py 로 교체.
- 기존 19장 로고 통일: r12·r18 은 이미 "massa" 라 건드리지 않음. 나머지 17장 중 10장은 Gemini 2단계(글자 지우기 → "massa" 넣기), 7장은 Gemini 가 글자를 못 지워서 scripts/fixlogo.py(로컬: 글자 영역 inpaint + Georgia "massa" 재작성, 기울기 인자 지원)로 처리.
- 결과: 마사지사 43명 전원 첫 사진 _uniform.png, 가슴 글자 "massa". 교체 사진은 ?v=<시각> 붙여 캐시 우회.
- 판단: 사진 원본·작업물(uniform_work/)은 인물 사진이라 git 에 넣지 않는다.
- (11/15 20:55) 사용자 결정: Gemini API 크레딧은 당분간 충전하지 않는다. 신규 마사지사 유니폼 변환은 Gemini 웹(수작업)으로 한다.
  → VPS 크론 uniform_backfill.py(매시 17분) 주석 처리로 중지(백업 /root/backups/crontab.bak-uniform-*). 되살리려면 해당 줄의 '# OFF ...: ' 접두어만 지우면 된다.

## 2026-11-19 마사지사 '갈 수 없어요' (수락 후 취소)
- 배경: 수락 후 마사지사가 못 오는 경우 버튼이 없어 손님이 대신 취소(MS-261107-7698 "스텝이 못온대요", MS-261109-2352). 그 취소가 손님 임박 취소로 잡힐 수 있었다.
- 범위: confirmed·on_the_way 만. in_progress(도착 후)는 제외 — 그때는 채팅·관리자로 처리.
- cancelled_by='provider' 는 서버(가드)가 정한다. 마사지사가 cancelled_by 를 직접 바꾸려 하면 거부(손님에게 제재를 떠넘기는 위조 차단). 기존 거절(requested→cancelled, rejected_at)은 cancelled_by 를 안 쓰므로 영향 없음.
- 손님 알림 kind 는 기존 'booking_cancelled' 재사용 → send-push TITLE 번역("예약이 취소되었습니다")이 그대로 적용, 본문에 사유가 붙는다. 새 kind 를 만들지 않아 send-push 변경 없음.
- 관리자에게 'booking_cancelled_by_provider' 알림(대체 마사지사 연결용).
- 네이티브 앱은 index.html 을 번들(codemagic cp ../index.html www/)하므로 웹 배포만으로는 앱 사용 마사지사에게 버튼이 안 보인다.
- 11/19 사용자 지시: 마사지사 사정으로 손님이 대신 취소한 MS-261107-7698·MS-261109-2352 를 cancelled_by='provider' 로 바로잡고 두 손님 제재 카운트 재계산(4→3, 2→1). 원본 행 백업 /root/massa-backups/bookings_2_provider_cancel_*.json
- 마사지사 제재(apply_provider_penalty)는 거절(rejected_at)만 센다. 수락 후 취소는 현재 마사지사 카운트에 안 들어간다.

## 2026-11-19 마사지사 제재 · 운영 콘솔 번역
- 수락 후 취소도 거절과 같은 규칙(30일 5 경고 · 8 노출저하 · 12 정지)으로 센다. 고객 노쇼 처리(no_show_at)는 제외. notify_booking_event 의 provider 분기에서 apply_provider_penalty 를 바로 부른다.
- 거절 제재는 사실상 꺼져 있었다: 거절 직후 재계산하는 곳이 없고, 매일 refresh_all_provider_penalties 는 reject_count>0 또는 penalty_level>0 인 사람만 돈다 → 처음부터 0인 사람은 영원히 0. 30일 실제 거절: Thanhtruc 9, Khánh Ngọc 5, Jin 3, My 2, Baoanh 1. 켜면 Thanhtruc 노출저하·Khánh Ngọc 경고. 사용자 결정 전까지 그대로 둠(Thanhtruc 은 시험 반영 후 0 으로 복구).
- 참고: Thanhtruc 11/11 거절 5건은 20초 안에 '.', 'h', 'g' 사유 — 묶음 신청(팬아웃)을 한꺼번에 거절한 것으로 보임. 팬아웃 거절을 제재에 넣을지도 같이 정해야 한다.
- 번역: Gemini 크레딧 소진(402)이라 emoi 와 같은 파파고→구글 순서. 키는 서버에서 emoi 컨테이너 환경변수를 massa .env 로 복사(값 출력 안 함), 백업 /root/massa-backups/massa.env.bak-*.
- 콘솔 번역은 화면에 보이는 글만, 4자 이상, 화면 언어가 ko 면 베트남어 성조 글자가 있는 글, vi 면 한글이 있는 글. 결과는 원문 옆 파란 '⟶ 번역'. 같은 글은 탭을 닫을 때까지 다시 요청하지 않는다.
- 11/19 사용자 결정: 거절 제재를 켜되 '여러 마사지사에게 같이 간 신청(같은 group_id 2건 이상)'의 거절은 세지 않는다. 모든 예약에 group_id 가 있어서(혼자 받은 신청도 1건짜리 그룹) 그룹 크기로 구분한다. 매일 재계산은 모든 마사지사(45명)를 돈다. 적용 직후: AN NA LE·Thanhtruc(수락 후 취소 1)·My(단독 거절 1) 각 1회, 제재 단계 0. sql/provider_penalty_solo.sql, 백업 /root/massa-backups/fn_penalty_solo_202611190559*.


## 2026-11-19 쇼핑몰 뼈대 결정 (사용자 답)
- 물품 등록은 'Claude 에게 요청' — 상품은 site-src/shop/products.json 에 두고, 물품이 생기면 Claude 가 넣고 배포한다. 콘솔 상품 화면은 만들지 않는다.
- 결제 전 단계는 '주문 요청 받기' — 이름·전화·주소를 받아 shop_order 표에 넣고 관리자 메일로 알린다. contact_request 와 같은 길(폼→표→트리거(pg_net)→notify-admin)이라 시크릿이 브라우저에 나가지 않는다.
- 언어는 '베트남어 기본 + 한·영' — 화면 글자는 3개 언어, 상품 이름·설명은 베트남어 하나.
- 주소는 massaviet.com/shop/ (같은 Caddy docroot, 배포 스크립트가 site/ 를 통째로 복사하므로 추가 설정 없음).
- 주문 합계는 브라우저가 계산해 보내므로 참고용이다. 결제가 없으니 관리자가 전화로 확인하고, 결제를 붙일 때 서버 계산으로 바꾼다.
- 관리자 알림은 메일만(contact_request 와 같음). 앱 푸시는 이번 범위 밖.

## 2026-11-20 · 쇼핑몰 가격 원칙 (무료 배송)
- 사장님 결정: 배송비는 손님에게 받지 않는다. 대신 판매가에 배송비 30,000₫와 결제 수수료 10%를 넣고, 전 상품 순마진 30% 이상을 지킨다.
- 계산식: 판매가 ≥ (원가 + 30,000) ÷ 0.6. 원가는 공급처 시트(쇼피 5L 통·Oil Care·yteloc 등) 값에 병·라벨·자수·포장 추정치를 더한 것이라 견적이 오면 다시 계산한다.
- 단가가 낮은 품목은 단품으로 팔면 배송비 때문에 손해라 묶음(2병·3병·5장 등)이나 세트로만 판다. 상품 id는 장바구니 호환 때문에 바꾸지 않고 이름·가격만 바꿨다.
- 상품 사진은 Gemini(같은 대화)로 기존 사진을 참조해 만든다. 태그 도메인·용량 글자가 틀리게 나오는 경우가 있어 확대해서 확인하고, 틀리면 해당 글자만 지우고 다시 써 넣는다.
## 2026-11-20 · 왁싱·마사지 신규 6종
- 신규 카테고리 wax(Wax lông / 왁싱 용품) 추가, 상품 6종(왁스 1kg, 홈·전문가 왁싱 세트, 샵용 팩, 부항 24컵, 마사지 크림 1kg).
- 원가는 공개 최저 판매가(websosanh·쇼피·라자다) 기준으로 보수적으로 잡음. 순마진 30.3~31.3%.
- 워머 단품·페이퍼/스틱 단품·비단뱀 오일 단품은 30% 마진 시 시장가보다 크게 비싸져 제외. 도매 견적 받으면 재계산.
- 단품 5종(워머, 스틱·페이퍼 200/200, 비단뱀 오일 50ml, 괄사 세트, 헤어밴드 5개)은 사용자 지시로 쇼피·라자다 시세에 맞춤. 순마진 2.9~18.8%, 손해(0 미만)는 금지.
- 단품 5종에 최소 주문 수량 2개(minQty) 적용. 2개 기준 순마진 12~34%. 워머·스틱/페이퍼·비단뱀 오일·괄사는 수량을 늘려도 상한이 19~24%라 30%는 불가(수수료 10%와 단가가 그대로라서).
- 2026-11-20 신규 17종(용량 변형 포함: 오일 250ml, 아로마 100ml, 크림 500g, 스크럽 500g/1kg, 핫스톤 20개, 볼 4개, 족욕 60포, 타월 10장 등 + 캔들·마사지건·목욕타월·구멍시트·가운·일회용 속옷). 원가는 기존 공급 원가 또는 websosanh 최저가. 이익 작은 아로마 100ml·목욕타월·가운·일회용 속옷은 minQty 2.
- 2026-11-20 네일 카테고리 추가: 젤 램프·드릴·큐티클 니퍼(min2)·네일팁 500(min3)·브러시 15(min2)·스타터 키트. 젤 폴리시·리무버는 화장품 신고 대상이라 제외. 화장품(나이아신아마이드 등)은 정품 브랜드 재판매로 결정, 유통사 공식 사진 받은 뒤 등록(AI 사진 금지).

## 2026-11-20 가방·파우치 카테고리
- bag 카테고리 신설(table 앞), 10종 추가. 원가=websosanh 공개 최저가, 판매가=시세 수준·순이익≥0, 저가품은 minQty 2~3.
- 단품 마진 2~9%로 얇음, 세트(bag-therapist-set)만 16.7%. 도매가 확보 시 재산정 필요.
- 이미지: Gemini 캔버스 저장 방식(다운로드 버튼 대신 JS canvas→a.download)으로 10장 생성.

## 2026-11-20 샵 노출·비교가
- 홈 상단 메뉴·푸터·첫 화면 버튼·사이트맵에 /shop/ 연결(build.py에도 반영).
- 할인 표시: 실제로 판 적 없는 '정가'는 쓰지 않음(베트남 허위 할인 표시 위험). 같은 샵 낱개 상품 합계를 products.json compare 필드로 넣고, 상세 설명에 계산 근거 한 줄을 붙임. 9개 상품.
- bag-therapist-set(449k)은 낱개 합계(407k)보다, wax-kit-home(479k)은 낱개 합계(464k)보다 비쌈 — 가격 재검토 필요.

## 2026-11-25 신규 마사지사 10명 첫 사진 유니폼 변환 (Gemini 웹)
- 대상: 11/17~11/25 가입 10명(photo_urls[1] 이 _uniform.png 아님). uniform_work/new_list.ps1 로 찾고 dl_new.py 로 n01~n10 내려받음.
- 방식: Claude in Chrome 으로 Gemini 웹 새 채팅마다 '이미지 만들기' + 3:4 + 원본·ref_uniform.png 첨부(file_upload, 클립보드 안 씀). 결과는 step2.ps1 로 가져와 cmp 로 얼굴 확인 → finish.py → apply_n.ps1(uniform_put.py).
- 개별 조정: n04(모자·브이 포즈·폰 캡처 테두리) 모자 벗기고 손 내리게, n05 손에 든 제품·간판 제거, n07 머리 위 선글라스·음료 제거, n08 가슴 문신 가리고 원본 스티커(허스키)가 결과에 남아 로컬 inpaint 로 지움, n09 1차는 머리카락이 로고를 가려 'mas' 만 보여 다시 생성(try1 보관).
- 같은 채팅에서 고쳐 달라고 하면 다른 얼굴이 나와서(n01 시험) 새 채팅으로 다시 만드는 것이 낫다.
- 결과: 마사지사 53명 전원 첫 사진 _uniform.png (verify.ps1: 53 0 53). 원본 파일은 저장소에 그대로 남음.

## 2026-11-25 마사지사 승인 푸시를 받는 사람 언어로
- 사용자 요청 "승인하면 승인 푸시를 보내자"를 확인해 보니, 관리자 화면(site/admin/index.html)이 승인할 때 이미 notifications(kind='approved')를 넣고 있었고 발송도 됐다(최근 승인 10명 모두 push_result=sent). 다만 제목·본문이 한국어로만 들어가 베트남 마사지사(토큰 lang=vi)가 한국어 푸시를 받았다.
- 조치: send-push 에 TITLE.approved 와 BODY.approved(vi/ko/en)를 넣어 기기 언어로 보낸다. 기기가 없어 메일로 갈 때도 베트남어 본문. 앱 알림 목록에는 DB 본문(한국어)이 그대로 보인다 — 관리자 화면 문구까지 바꾸려면 사이트 배포가 필요해 이번에는 손대지 않음.
- 배포: 서버 파일 = git HEAD 확인 후 백업(index.ts.bak-approved-i18n-*), 교체, functions 재시작(healthy, 무인증 401). 관리자 계정으로 [TEST] approved 1건 → sent(ko).

## 2026-12-02 신규 마사지사 8명 첫 사진 유니폼 변환 (Gemini 웹)
- 대상: new_list.ps1 결과 8명(11/25 Trâm mèo ~ 12/1 Diệu Ái). dl_new.py 에 접두어 인자 추가(`python dl_new.py m` → m01~m08, mlist.txt, m_new_sheet.jpg), apply_n.ps1 은 nlist.txt·mlist.txt 둘 다 찾게 함.
- 방식: 새 채팅마다 '이미지 만들기' + 3:4 + 원본·ref_uniform.png 첨부(file_upload 는 device_stage_files 로 올린 /mnt/user-data/uploads 경로). 결과는 Downloads 대신 canvas→PNG 로 kids\stillrecv.py(8769, ep01 모드) 에 넘겨 받고 <n>_gemini.png 로 옮김 → cmp.py 로 얼굴·로고 확인 → finish.py → apply_n.ps1.
- 개별 지시: m02 앉은 자세→선 자세, m03 리본 제거, m04(남) 흰 가운·손 흔들기·간판 제거, m05 폰 화면 아이콘·워터마크 무시, m06(남) 가방끈 제거, m07 GUESS 글자 제거, m08 머리띠 유지.
- 결과: 8명 모두 한 번에 통과(재생성 없음). verify 60 0 60. 원본은 저장소에 그대로 남음.

## 2026-12-02 공급업체 관리 위치
- 사용자: 지표(/admin)에 들어간 '쇼핑몰 공급업체'를 쇼핑몰 화면(카테고리 칸 아래)으로 옮기기. 공개 페이지라 관리자에게만 보이게 하기로 합의.
- 세션 공유: /admin 과 /shop 이 같은 origin 이라 supabase 세션 키 sb-api-auth-token 을 같이 씀. 토큰이 없으면 supabase 를 아예 불러오지 않음.
- 서버 직접 수정이 저장소에 없으면 전체 배포가 지워 버림 → 이번엔 바뀐 파일만 scp 로 올림.
- 이 폴더(device bash)에서 git commit 하면 .lock 을 못 지움 → 커밋은 Windows git 으로.


## 2026-12-06 거짓 완료 막기·자동 종료 구분·채팅 연락처
- 발단: HWANG KWONSU 예약 7건 확인. 5건은 매시 7분 complete_stale_bookings 자동 완료(완료 시각 초까지 같음), Baoanh 2건은 수락·출발·완료를 1~3분 안에 누름(3025 는 예약 24분 전, 8148 은 새벽 2시 예약을 08:43 에 수락). 채팅에서 마사지사들이 번호·주소를 물음, 손님은 앱 채팅에 답하지 않음.
- 결정(사용자): 예약 시각 전에는 수락만. 자동 완료는 '자동 종료'로 따로 세어 실제 완료와 구분. 번호 교환을 막아 앱 채팅으로 유도.
- 구현 선택: 시각 규칙은 서버(guard_booking_write)에서 — 화면만 막으면 옛 앱·iOS 번들이 뚫는다. 출발은 예약 전에도 허용(이동 시간). 도착은 30분 전부터, 완료는 예약·수락 중 늦은 시각 + 30분부터.
- auto_completed 는 status 를 바꾸지 않는 표시 칸이다. 그래서 추천인 보상·파트너 수수료 트리거(완료 시 발동)는 자동 종료에도 그대로 돈다 — 바꾸려면 따로 결정 필요.
- 지난 자동 완료 표시는 /var/log/massa_expire.log 의 실행 시각과 completed_at 이 맞는 것만(매시=같은 now(), 자정=date 뒤 30초 이내). 29건.
- 채팅: 기존 guard_no_contact_in_message 가 이미 베트남 번호·메신저 이름을 막고 있었다. 해외 번호(+, 82 1x)와 'xin số/sđt/số liên lạc/전화번호/연락처' 표현을 추가. 앱은 hint=contact_blocked 를 번역 문구로 보여 준다(전에는 한국어 원문이 그대로 떴다).
- 재현 DB: 운영 public·auth 를 pg_dump --schema-only --no-privileges 로 받아 로컬 PG16 에. --no-privileges 라 테스트에서 authenticated 에 표 권한을 준다.

## 2026-12-06 18:20 Baoanh 거짓 완료 2건 취소, 자동 종료 보상 유지
- MS-261205-8148, MS-261206-3025 를 status=cancelled, cancelled_by=admin, completed_at=null 로 바꿨다. 이전 행은 VPS /root/backups/baoanh_before_20261206.json.
- 두 건에는 referral_rewards·partner_bookings 행이 없어 되돌릴 보상이 없었다.
- 지난 예약을 뒤늦게 정정한 것이라 같은 트랜잭션에서 손님 취소 알림(notifications 2행)을 지웠다. 푸시는 나가지 않았다.
- 사용자 결정: 자동 종료(auto_completed)에도 추천인 보상과 파트너 수수료를 지금처럼 붙인다. 마사지사가 완료를 깜빡할 수 있기 때문이다. 트리거는 그대로 둔다.

## 2026-12-06 19:00 관리자 화면 '완료' 표현 정리
- 사용자 지적: 최종 완료(마사지사 확인)가 아니면 '완료'라고 쓰면 안 된다.
- 마사지사 순위·마사지사 활동(admin_dashboard top, admin_provider_activity)은 완료와 자동 종료를 따로 센다. 이상 예약 목록은 자동 종료 건을 '자동 종료'로 표시한다. 거래액 설명은 '완료·자동 종료된 예약의 거래액'(보상·수수료는 자동 종료에도 붙으므로 거래액에는 포함).
- 손님·마사지사 앱(index.html STATUS_KO)은 아직 자동 종료도 '완료'로 보인다.

## 2026-12-06 19:15 예약 상태 이름과 완료 흐름 (사용자 결정)
- 상태: 요청(requested) → 수락(confirmed) → 이동 중·진행 중 → 완료(마사지사가 누름) / 자동 완료(auto_completed) / 취소 / 노쇼. 앱은 stLabel(b) 가 언어별로 바로 고른다('요청'·'수락'은 DICT 에 버튼 뜻으로 있어서 사전을 쓰지 않음).
- 끝나는 시각(scheduled_at + 코스 시간)에 완료 안 누른 마사지사에게 complete_reminder 알림 1번(remind_complete_bookings, bookings.complete_reminded_at).
- 끝나는 시각 + 2시간이 지나면 자동 완료(complete_stale_bookings, 전에는 1시간). 크론은 매시 7분 → 10분마다 remind → complete.
- '2시간'은 끝나는 시각부터 센다고 가정하고 사용자에게 알림. iOS 앱 화면 문구는 다음 스토어 빌드부터.
- 서버 백업: /root/backups/*-20261206-1915 (앱·관리자 index, crontab), send-push 는 index.ts.bak-approved-i18n-<시각>.

## 2026-12-11 신규 마사지사 17명 첫 사진 유니폼 변환 (Gemini 웹)
- 대상: new_list.ps1 결과 17명(12/2 Smile ~ 12/10 hana spa 2명). `python dl_new.py p` → p01~p17, plist.txt, p_new_sheet.jpg. apply_n.ps1 이 plist.txt 도 읽게 함.
- 방식: gemini.google.com/image 로 바로 열면 '이미지 만들기' 모드라 메뉴를 거치지 않아도 된다. 원본·ref_uniform.png 를 file_upload 로 첨부 → 가로세로 비율 3:4 → 프롬프트 → 전송.
- 결과 받기: 생성 이미지가 blob: URL 이라 fetch 는 막힘(확장 프로그램이 fetch 를 가로챔). img 를 canvas 에 그려 PNG 로 만들고, 이 탭에서 window.open('http://127.0.0.1:8769/','recvp') 로 연 recv 창에 postMessage → kids\ep09\stills\pNN.jpg 로 저장 → pNN_gemini.png 로 옮김. 다른 탭이 연 'recv' 창은 이름으로 못 찾는다(빈 탭이 새로 열림).
- 프롬프트: 12/2 와 같은 'Clothing swap only… keep the head exactly…' 에 "Half-body portrait framed from the top of the head to the waist, face large and clear" 를 넣었다. 'head to hips' 로 한 p01 1차는 전신에 가깝게 나와 얼굴이 작아서 다시 만들었다(p01_gemini_try1.png 보관).
- 개별 지시: p01 고양이 귀 머리띠·목걸이 제거, p02 사진 위 시간·주소 글자 무시, p03·p10 앉은 자세→선 자세, p03 보라 조명·가방 제거, p04 뒤 포스터·사람 제거, p05·p08·p12 얼굴 만지는 손 내림, p06 기존 갈색 유니폼 교체, p07·p14 문신 안 보이게, p15 팔찌 제거·머리 만지는 손 내림, p16 재킷·가방 제거, p17 휴대폰·시계 제거.
- 결과: 17명 교체, verify 77 0 77. 원본은 저장소에 그대로 남음.
- 이 작업은 키즈 9화 사진과 같은 Gemini 이미지 한도를 쓴다(18장 사용).

## 2026-12-11 손님 근처 마사지사 지도 (사장님 결정, 10/27 '예약 전 위치 비공개'를 바꿈)
- 요청: 손님이 지도에서 근처 마사지사(사진 동그라미)를 보고 눌러 신청. 마사지사는 앱을 열 때 위치 허용을 안내받고, 한 번 허용하면 다시 묻지 않음. 위치 허용을 권하는 푸시.
- 사용자 선택(질문 3개): 약 1km 칸 / 핀에 사진+이름+시작가 / 앱 열 때 갱신·24시간 지나면 숨김.
- 저장 위치: 새 표 provider_area(numeric(5,2) 좌표). providers.lat/lng 는 divert_provider_private 가 provider_private 로 돌리므로 쓰지 않는다. 쓰기는 set_my_area(승인된 본인만, 서버 round 2자리, 서버 시각), 읽기는 map_providers(승인·활동·24시간 안). 표 직접 읽기·쓰기 권한 없음. 테스트 sql/test_provider_area.sql 7개 통과(운영 DB 트랜잭션 후 rollback) 뒤 적용.
- 11번 규칙: 새 표·함수만 생겨 옛 앱에 영향 없음 → SQL 먼저 적용, 웹 배포(app.massaviet.com) 완료. 네이티브 앱은 index.html 번들이라 새 빌드가 나가야 앱 사용자에게 보인다.
- 시작가: 마사지사 대부분이 provider_services 행이 없다(77명 중 1명만). 예약 메뉴처럼 종류별 전체 코스(masseur=massage, therapist=therapist_care)의 priceOf 최솟값으로 '500,000₫~' 표시. 행이 있으면 그 코스만.
- 같은 칸 여러 명은 핀 하나 + 빨간 인원수, 누르면 목록 팝업 → 프로필(기존 예약 흐름). 한 명이면 바로 프로필. 정지 중(suspended_until 미래)은 뺀다.
- 마사지사 쪽: initProvArea(앱 켤 때) — 권한 granted 또는 이 기기에서 허용한 적 있음(localStorage massa.area)이면 조용히 저장. prompt 면 매번 안내 시트(나중에/위치 허용). denied 면 권한창이 다시 안 뜨므로 묻지 않는다. 푸시 kind 'area_prompt' 를 누르면 initProvArea.
- 시험: 로컬 서버 + fetch 가로채기로 map_providers 가짜 5행(실제 마사지사 id) → 핀 4개(같은 칸 2명 숫자 2), 팝업 → 프로필 열림 확인. 마사지사 안내 시트는 마사지사 계정 로그인이 필요해 화면으로는 확인 못 함.
- 남은 일: 안드로이드·iOS 빌드 제출(사용자 확인 후), 새 빌드가 풀린 뒤 위치 허용 푸시(area_prompt, provider_area 없는 승인 마사지사) 발송. send-push 는 모르는 kind 면 DB title/body 를 그대로 쓴다.
- (12/11 14:00) 스토어 제출: Codemagic 무료 macOS 448/500 분에서 시작. 안드로이드 #23(3분 58초) 1.1.115 → Play 초안 → 출시 노트 ko/en/vi → 검토 제출('검토 중인 변경사항'). iOS #51 은 pod install 실패 — @capacitor-community/admob ^8.3.0 이 8.5.1 로 풀렸고 8.4+ 의 podspec 이 WebViewNativeUIEngine 에 의존하는데 CocoaPods 에서 찾지 못했다. capacitor/package.json 을 8.3.0 으로 고정(1.0.27 이 쓰던 버전, 의존성 Google-Mobile-Ads-SDK 13.11.0·UMP 만) → #52 성공. 안드로이드 1.1.115 는 8.5.1 로 빌드됐다(JS API 동일).
- App Store Connect 는 로그인 세션이 만료돼 심사 제출을 사장님 로그인 뒤로 미뤘다.
- (12/11 14:05) 사장님 로그인 뒤 App Store Connect 1.0.28 에 빌드 75 선택, '이 버전에서 업그레이드된 사항' ko·vi·en 입력, 심사 제출(심사 대기 중). 위치 허용 푸시는 두 스토어에서 풀린 뒤 보낸다.

- (12/12 13:2x) 사장님 확인으로 두 스토어 업데이트가 풀려 위치 허용 푸시를 보냈다. notifications 에 kind='area_prompt', 베트남어 제목·본문을 직접 넣음(send-push 는 모르는 kind 면 DB 글을 씀). 대상은 승인·활동 중이고 provider_area 행이 없는 66명(그 시점 허용 0명). 결과 sent 37, no_device 29(앱 푸시 토큰이 없는 사람).

## 2026-12-12 지도 대략 위치 결정
- 사용자 요청으로 '24시간 지나면 숨김'을 '24시간 지나면 도시 대략 위치로 표시'로 바꿨다. 실제 위치가 아니라 도시 중심에서 id 해시로 정한 고정 자리라 개인 위치는 드러나지 않는다. 오래된 GPS 는 쓰지 않는다.
- 도시 좌표 표는 함수 안 values 에 있다. 새 city_code 가 생기면 표에 한 줄 더한다(없으면 지도에 안 나옴).
- 한 칸(0.01도)에 여러 명이면 숫자 배지·목록 팝업으로 보인다.

- 2026-12-12 신고 오용: 마사지사가 채팅 🚩로 자기 자신을 신고(self_report 6건 확인). 서버를 바꾸지 않고 앱에서 취소/손님 신고를 나눈다. 손님 대상 신고는 관리자 화면에서 target_name '손님'으로 보이고, 제재 버튼은 providers 에 맞는 행이 없어 아무것도 바뀌지 않는다(손님 제재 기능은 별도).
- 2026-12-12 박장성은 2025-07 박닌성에 합병. 지역 이름을 '박닌 (박장)'으로, 프엉 15곳은 산업단지(옌퐁·꿰보·VSIP·꽝쩌우·딘짬·번쭝) 주변 위주로 골랐다. 사용자: 중국인이 많아 마사지 수요가 큰 곳.

- 12/27 유니폼 변환 q묶음: 23장 모두 육안 검수(얼굴 동일인, 로고 착용자 왼쪽 가슴) 통과. q19는 1차 noimg로 재시도해 성공.

## 2026-12-28 자동 완료 오처리 (MS-261227-9875) 와 규칙 변경
- 사건: 사용자 테스트 예약. hana spa 수락 10:17·출발 10:18(약속 13:00), 채팅 "위치 안 보임·전부 한국어" → 10:53 "k làm hủy giúp em". 취소 버튼 안 눌러 on_the_way 로 남음 → 14:30 완료 알림 → 16:30 자동 완료. 결제·보상·수수료 0.
- 정정: session_replication_role=replica 로 트리거(알림·apply_provider_penalty) 없이 cancelled/provider, auto_completed=false. 제재는 주지 않았다.
- 규칙: complete_stale_bookings 는 in_progress 만. 수락·이동 중은 남겨 두고 관리자 예약 목록에 '확인 필요'(끝+2h 지남). remind_complete_bookings 는 그대로(수락·이동 중에도 완료 알림 1회).
- 지난 자동 완료 39건(이번 건 제외): 출발 알림 없음 34, 출발만 5. 진행 중(도착)은 알림 종류가 없어 과거 기록으로 판별 불가. 손님 후기 있는 건 4(실제 시술 가능성 높음). 수수료율 0이라 수수료 영향 0, 추천·파트너 보상 0.
- 완료 건수 반영처: 마사지사 앱 정산 화면 '완료' 수(rows status=completed, 자동 포함), admin_provider_list/fees 의 done_recent(승급 기준 30일 20건, 현재 최대 4건이라 영향 없음). 관리자 지표는 12/06부터 '자동 완료'로 따로 셈. 손님 화면엔 마사지사 완료 수가 안 나온다.
- 번역: 호텔명·주소 마사지사 언어 표시와 지도 보기는 12/27 71e2e55(웹, 이 사건 직후)로 이미 반영. 스토어 앱은 1/1 Codemagic 빌드부터. 이번에 프론트 통과 방법(front_desk_note, 선택 문구 3개 DICT 있음)을 카드에 추가.
- site/admin/index.html 은 site-src/admin 에서 build.py 가 복사하는 산출물이다. 둘 다 고쳐야 한다.

## 2026-12-28 마사지사 게임식 사용법 가이드
- 사용자: 안내 카드가 아니라 "앱의 기능을 하나씩 알려주는, 게임처럼" — 실제 '받은 신청' 화면 위에서 버튼을 비추는 방식으로 결정.
- 구조: index.html loadIncoming 바로 뒤 모듈(TOUR 12단계). 어두운 덮개(#tourOv)가 모든 탭을 가로채고, 비춘 요소 안을 누를 때만 다음으로 간다 → 진짜 버튼 핸들러는 절대 안 불린다.
- 연습 카드(#tourCard)는 화면에만. 상태는 TOUR_ST 로 바뀌고 stLabel 로 표시. 출근 스위치·자동 출퇴근·갈 수 없어요·정산 탭은 '다음' 버튼으로 설명만.
- 처음 '받은 신청'을 그릴 때 localStorage massa.provTour 없으면 자동 시작(빈 목록 경로 포함). '🎮 사용법 배우기' 버튼(#tourBtn)으로 다시. 가이드 중에는 loadIncoming 이 다시 그리지 않는다.
- 문구 17개 DICT(vi/en/zh/ja) 추가. 기기별 저장이라 폰을 바꾸면 한 번 더 뜬다.

## 2026-12-29 손님 예약 제한
- 계기: 다낭 Hằng 이 Zalo 로 '왜 한 사람이 여러 번 예약하나' 질문. 12/28 밤 한 손님이 답 없이 여러 건 신청, 계정 삭제로 이력이 사라진 뒤 비슷한 새 계정이 다시 신청(같은 사람인지는 미확정).
- 규칙: 같은 묶음(group_id·시각 같음)은 1건. 안 받고 지난 신청, 약속에서 3시간 지난 수락 예약은 끝난 것으로 본다(마사지사가 완료를 안 누르는 일이 많아 손님이 영영 막히지 않게).
- 탈퇴 이력은 전화·이메일 원문을 저장하지 않는다. 새 제한은 재가입만으로 걸지 않고, 남아 있던 제한 기간만 이어받는다.
- profiles 삭제 트리거라 앱 탈퇴·관리자 삭제 둘 다 적용.
- '손님 답 없음' 취소는 cancelled_by='no_reply'. 전에는 답이 없어 취소해도 cancelled_by='provider' 라 마사지사 벌점(reject_count)에 들어갔다. keep_penalty_on_delete·apply_customer_penalty 의 최신 정의는 sql/cancel_no_reply.sql 이다(customer_booking_limit.sql 을 다시 돌리면 되돌아간다).
- 사용자 결정(12/29): 자동 완료는 실제로 하고 돈 받은 게 아니므로 실적에서 뺀다. 상태는 바꾸지 않고 세는 함수에서만 뺀다 — 손님 후기(별 5개, 글 없음)가 달린 4건(MS-261108-5899·261205-8553·261205-0345·261205-9826)이 있어 되돌릴 수 있게 남겼다. 바꾸기 전 함수는 VPS /root/backups/massa_fn_before_autoexclude_*.sql.
- 12/29 유니폼 s묶음: Gemini 탭이 뒤에 있으면 업로드·생성이 멈춘 것처럼 보인다 — 탭을 앞에 두고, 파일은 페이지에 임시 input 을 붙여 받은 뒤 프롬프트 칸에 paste 이벤트로 넘기면 바로 붙는다. s03 원본은 HEIC(이름만 webp)라 dl_new.py·cmp.py 에 pillow_heif 추가. 이번 묶음은 finish.py(Gemini 표시 지우기)를 쓰지 않고 ✦ 표시를 남겼다.

## 2026-12-30 손님 무응답 원인 조사 (읽기만)
- 수락된 예약 65건 중 사용자 테스트 1건을 뺀 64건, 손님 33명. 손님이 채팅에 답한 예약 9건.
- 푸시 받을 기기 없음 16건 → 답 0. 푸시 발송 성공 48건 → 답 9. 답은 모두 수락 뒤 5분 안에 왔다.
- 수락이 5분 안이었던 44건도 대부분 무응답이라 수락 속도가 원인은 아니다. 33명 중 20명이 가입 30분 안에 첫 예약, 답 없던 26명 중 나중 날짜 재방문 기록은 2명. 예약 4건 이상 손님 3명이 23건(답 2건).
- 한계: messages.read_at 이 한 건도 없어(12/27 추가, 스토어 앱 미반영) 메시지를 봤는지는 알 수 없다. app_visit 은 하루 1줄이라 같은 날 재접속은 안 보인다.
- 제안: 수락 뒤 손님이 '방문 확인'을 눌러야 확정, 10분 안에 없으면 자동 취소(사용자 결정 대기).

## 2026-12-30 방문 확인 기능의 결정
- 배경: 수락된 64건에서 답한 손님은 33명 중 9명이고, 답은 모두 5분 안에 왔다. 그래서 10분으로 정했다(사용자 승인).
- 새 화면이 만든 예약(bookings.needs_confirm)에만 적용한다. 옛 앱에는 버튼이 없어 자동 취소하면 멀쩡한 손님이 잘린다.
- 수락 뒤 채팅으로 말을 건 손님은 자동 취소하지 않는다. 연락이 되는 사람이기 때문이다. 출발은 확인 버튼을 눌러야 열린다.
- cancelled_by='no_confirm' 은 마사지사 벌점과 손님 임박 취소 횟수 어디에도 안 들어간다. 처음에는 30일 2회면 7일 제한을 걸었으나, 고객 유치가 우선이라는 사용자 결정으로 같은 날 없앴다(sql/visit_confirm_no_block.sql).
- 며칠 뒤 예약이나 밤늦은 수락도 똑같이 10분이다. 자는 손님이 취소될 수 있어 실제 사례를 보고 조정한다.
- 되돌리기: VPS /root/backups 의 massa_fn_before_visit_confirm.sql, massa-index.bak-1230, massa-send-push.bak-1230, crontab.bak-1230
## 2026-12-31 귀 청소를 마사지 메뉴에 넣은 이유
- 귀 청소는 '홈뷰티(therapist_care)' 에 있었지만 홈뷰티로 등록한 사람이 0명이고, 예약 재배정(fanout_stale_bookings)도 처음 마사지사와 같은 kind 에게만 간다. 홈뷰티에 두면 예약해도 받을 사람이 없다. 그래서 massage 분류, massage_type 'ear' 로 새로 만든다(사용자 결정).
- GLOW 는 Earwax 40분, 표본 10명 400,000~500,000đ(중앙값 400,000). 금액·시간 모두 중앙값에 맞췄다. 출처 scripts/glow_prices.json(2026-09-06 하노이 40명).
- 마사지 메뉴는 60·90·120분 칩과 시간이 정확히 같은 코스만 보여 준다. 귀 청소는 40분 하나뿐이라, '그 종류의 활성 코스가 하나뿐이면 칩과 관계없이 그 코스'로 고쳤다. 시간이 여러 개인 종류는 예전과 같아 120분을 고르고 60분 값으로 잡히는 옛 문제는 다시 생기지 않는다.
- 순서(CLAUDE.md 11): 앱을 먼저 낸다. DB 에 ear 코스가 없으면 카드가 안 그려지므로 새 앱이 먼저 나가도 문제없다. 서버를 먼저 올리면 옛 앱은 카드를 못 그리지만, 지도 '최저가'가 400,000₫~ 로 내려가 보인다(옛 앱은 고를 수 없는 값).
- 핫스톤은 이미 GLOW 중앙값과 같아 금액을 건드리지 않는다. 등록 신청 목록(AP_SVCS)에만 넣는다.

## 2027-01-01 — 마사지사 프로필 수정
- 대표 사진(첫 장)은 수정 화면에서 잠갔다. 운영 원칙이 '첫 사진은 유니폼 AI 변환'이고 Gemini API 크레딧이 없어 앱에서 바꾸면 원본이 그대로 나간다.
- 예전 '내 정보·서류 저장'은 빈 신청서의 사진으로 기존 사진을 통째로 덮고, 지역을 고르면 서버 규칙에 막혔다. 이제 서류·계좌만 저장한다.
- 제공 서비스를 바꾸면 트리거(trg_zz_sync_provider_services)가 provider_services 를 맞춘다. 새 코스를 services 에 추가할 때는 이미 고른 사람에게도 채워야 한다(ear_service.sql 에 넣어 둠).

## 2027-01-02 — 한글이 남던 이유와 고친 방식
- 화면 번역은 글자 덩어리가 사전(DICT)과 통째로 같을 때만 됐다. '아로마테라피 60분'·'💬 채팅'·'450,000₫ 결제하기' 처럼 값이나 이모지가 붙으면 못 찾았다. 호출부를 하나씩 고치지 않고 trOne 이 못 찾으면 trMix 가 이어서 찾는다.
- 사전 키의 {0} 은 아무 글자, {#0} 은 숫자·금액 자리다. 새 문구를 이어 붙여 만들면 이 모양으로 사전에 한 줄 넣으면 된다.
- 채팅 말풍선과 후기 글은 사람이 쓴 글이라 조각내 옮기지 않는다.
- DB 값(services.name, profiles.nationality)은 한국어 그대로 둔다. 보일 때만 바꾼다.
