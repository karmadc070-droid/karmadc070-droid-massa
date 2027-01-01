// 아직 안 보낸 알림(notifications.pushed_at 이 빈 행)을 그 사용자의 아이폰에 APNs 푸시로 보낸다. DB 트리거(pg_net)와 1분 크론이 부른다.
// APNs 코드는 VIBI challenge-push 와 같다(같은 Apple 팀의 APNs 키를 쓴다). 공개 엔드포인트라 notify-admin 과 같은 공유 시크릿으로 막는다.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const TOPIC = "app.massa.hanoi";
const NOTIFY_SECRET = Deno.env.get("NOTIFY_SECRET") ?? "";
const RESEND_KEY = Deno.env.get("RESEND_KEY") ?? "";
const MAIL_FROM = "massa <massa@moahagwon.com>";
const json = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "Content-Type": "application/json" } });

function b64url(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
// .env 에는 키가 한 줄로 들어 있고 줄바꿈이 글자 그대로의 \n 으로 적혀 있어서 그것도 지운다.
function pemToDer(pem: string): Uint8Array {
  const body = pem.replace(/\\n/g, "").replace(/-----BEGIN [^-]+-----/g, "").replace(/-----END [^-]+-----/g, "").replace(/\s+/g, "");
  const bin = atob(body);
  const der = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) der[i] = bin.charCodeAt(i);
  return der;
}

// APNs 토큰은 1시간 유효하고 20분보다 잦게 만들면 안 된다 → 인스턴스가 살아 있는 동안 30분 캐시
let apnsJwt: { token: string; at: number } | null = null;
async function getApnsJwt(): Promise<string | null> {
  const teamId = Deno.env.get("APPLE_TEAM_ID");
  const keyId = Deno.env.get("APNS_KEY_ID");
  const p8 = Deno.env.get("APNS_PRIVATE_KEY");
  if (!teamId || !keyId || !p8) return null;
  if (apnsJwt && Date.now() - apnsJwt.at < 30 * 60 * 1000) return apnsJwt.token;
  const now = Math.floor(Date.now() / 1000);
  const header = b64url(new TextEncoder().encode(JSON.stringify({ alg: "ES256", kid: keyId })));
  const payload = b64url(new TextEncoder().encode(JSON.stringify({ iss: teamId, iat: now })));
  const input = `${header}.${payload}`;
  const key = await crypto.subtle.importKey("pkcs8", pemToDer(p8), { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(input));
  apnsJwt = { token: `${input}.${b64url(new Uint8Array(sig))}`, at: Date.now() };
  return apnsJwt.token;
}

// App Store·TestFlight 빌드는 production, Xcode 직접 설치는 sandbox. production 먼저 보내고 BadDeviceToken 이면 sandbox 로 다시 보낸다.
const APNS_HOSTS = ["https://api.push.apple.com", "https://api.sandbox.push.apple.com"];

// kind·booking_id 는 알림 data 로 앱에 전달된다 → 누르면 index.html 이 해당 화면을 연다.
// ★ apns-collapse-id 는 반드시 넣는다. 수락할 때까지 30초마다 다시 보내는데(2026-10-18),
//   이게 없으면 아이폰에 알림이 10개 쌓인다. 안드로이드 웹푸시의 tag 와 같은 역할 —
//   같은 값으로 보내면 쌓이지 않고 그 자리에서 덮어쓰며 다시 알린다.
//   예약은 건별로 묶고(booking_id), 그 외는 종류별로 묶는다. 최대 64바이트.
// image: 있으면 mutable-content 를 켜서 앱의 알림 사진 확장(NotificationService, 1.0.22~)이 image_url 을 받아 붙이게 한다.
// 확장이 없는 옛 버전은 이 값을 무시하고 글자로만 보여 준다.
async function sendApns(jwt: string, token: string, title: string, body: string, kind: string, bookingId: string | null, providerId: string | null = null, image: string | null = null) {
  const aps: Record<string, unknown> = { alert: { title, body }, sound: "default" };
  if (image) aps["mutable-content"] = 1;
  const payload = JSON.stringify({ aps, kind, booking_id: bookingId, provider_id: providerId, image_url: image });
  const collapseId = (bookingId ? `b-${bookingId}` : `k-${kind}`).slice(0, 64);
  let lastError = "";
  for (const host of APNS_HOSTS) {
    const res = await fetch(`${host}/3/device/${token}`, {
      method: "POST",
      headers: { authorization: `bearer ${jwt}`, "apns-topic": TOPIC, "apns-push-type": "alert", "apns-priority": "10", "apns-collapse-id": collapseId, "content-type": "application/json" },
      body: payload,
    });
    if (res.ok) return { ok: true, gone: false, error: "" };
    const txt = await res.text();
    // 앱을 지운 기기는 410 Unregistered → 토큰을 지운다
    if (res.status === 410 || txt.includes("Unregistered")) return { ok: false, gone: true, error: `${res.status} ${txt}` };
    // 토큰 환경이 반대이거나, 키가 한쪽 환경 전용이면 다른 호스트로 다시 보낸다.
    if (txt.includes("BadDeviceToken") || txt.includes("BadEnvironmentKeyInToken")) {
      lastError += `${host} ${res.status} ${txt} `;
      continue;
    }
    return { ok: false, gone: false, error: `${res.status} ${txt}` };
  }
  // 두 호스트 모두 BadDeviceToken 이면 죽은 토큰, 키 환경 문제면 토큰은 남기고 오류를 알린다.
  if (lastError.includes("BadEnvironmentKeyInToken")) return { ok: false, gone: false, error: lastError };
  return { ok: false, gone: true, error: lastError };
}

// ── 웹푸시 (안드로이드 TWA·브라우저) ──────────────────────────
// 안드로이드는 TWA 라 APNs 도 네이티브 FCM 도 못 쓴다. 표준 Web Push + VAPID 로 보낸다.
// Firebase 프로젝트는 필요 없다. 브라우저가 준 endpoint 로 그냥 POST 한다.
//
// ★ 본문을 싣지 않는다(payload 없음). 본문을 실으려면 aes128gcm 암호화가 필요한데,
//   서비스워커가 고정 문구로 알림을 띄우는 것으로 충분하다. 내용은 앱을 열면 보인다.
const VAPID_PRIVATE = Deno.env.get("VAPID_PRIVATE_KEY") ?? "";
const VAPID_PUBLIC = Deno.env.get("VAPID_PUBLIC_KEY") ?? "";
const VAPID_SUBJECT = Deno.env.get("VAPID_SUBJECT") ?? "mailto:support@massaviet.com";

// VAPID JWT 는 수신 서버(origin)마다 다르고 최대 24시간이다. origin 별로 12시간 캐시한다.
const vapidJwts = new Map<string, { token: string; at: number }>();
async function getVapidJwt(origin: string): Promise<string | null> {
  if (!VAPID_PRIVATE) return null;
  const hit = vapidJwts.get(origin);
  if (hit && Date.now() - hit.at < 12 * 60 * 60 * 1000) return hit.token;
  const header = b64url(new TextEncoder().encode(JSON.stringify({ typ: "JWT", alg: "ES256" })));
  const payload = b64url(new TextEncoder().encode(JSON.stringify({
    aud: origin, exp: Math.floor(Date.now() / 1000) + 23 * 60 * 60, sub: VAPID_SUBJECT,
  })));
  const input = `${header}.${payload}`;
  // VAPID 개인키는 raw d 값(base64url 32바이트)이라 JWK 로 넣는다.
  const key = await crypto.subtle.importKey(
    "jwk",
    { kty: "EC", crv: "P-256", d: VAPID_PRIVATE, x: b64url(b64urlToBytes(VAPID_PUBLIC).slice(1, 33)), y: b64url(b64urlToBytes(VAPID_PUBLIC).slice(33, 65)), ext: true },
    { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"],
  );
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(input));
  const token = `${input}.${b64url(new Uint8Array(sig))}`;
  vapidJwts.set(origin, { token, at: Date.now() });
  return token;
}
function b64urlToBytes(s: string): Uint8Array {
  const pad = "=".repeat((4 - (s.length % 4)) % 4);
  const bin = atob((s + pad).replace(/-/g, "+").replace(/_/g, "/"));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

async function sendWebPush(subJson: string) {
  let endpoint = "";
  try { endpoint = JSON.parse(subJson).endpoint ?? ""; } catch { /* 깨진 구독 */ }
  if (!endpoint) return { ok: false, gone: true, error: "구독 정보를 읽을 수 없습니다" };
  const origin = new URL(endpoint).origin;
  const jwt = await getVapidJwt(origin);
  if (!jwt) return { ok: false, gone: false, error: "VAPID_PRIVATE_KEY 가 없습니다" };
  const res = await fetch(endpoint, {
    method: "POST",
    headers: {
      authorization: `vapid t=${jwt}, k=${VAPID_PUBLIC}`,
      ttl: "3600",
      urgency: "high",
      "content-length": "0",
    },
  });
  if (res.ok) return { ok: true, gone: false, error: "" };
  const txt = await res.text();
  // 404·410 은 구독이 사라진 것 — 토큰을 지운다.
  if (res.status === 404 || res.status === 410) return { ok: false, gone: true, error: `${res.status} ${txt}` };
  return { ok: false, gone: false, error: `${res.status} ${txt.slice(0, 200)}` };
}

// ── 안드로이드 네이티브 (FCM HTTP v1) ────────────────────────
// 웹푸시로는 소리·헤드업 배너를 못 낸다. 네이티브 앱은 '알림 채널'을 직접 만들 수 있고
// (native.js 에서 massa_booking, importance 5), 서버가 channel_id 를 실어 보내야 그 채널이 쓰인다.
//
// FCM HTTP v1 은 서비스 계정으로 OAuth2 토큰을 받아야 한다. 레거시 서버키는 폐지됐다.
const FCM_SA = Deno.env.get("FCM_SERVICE_ACCOUNT") ?? "";   // 서비스 계정 JSON 통째로

let fcmTok: { token: string; at: number } | null = null;
async function getFcmAccessToken(): Promise<{ token: string; projectId: string } | null> {
  if (!FCM_SA) return null;
  let sa: { client_email: string; private_key: string; project_id: string };
  try { sa = JSON.parse(FCM_SA); } catch { return null; }
  // 액세스 토큰은 1시간짜리다. 50분 캐시한다.
  if (!fcmTok || Date.now() - fcmTok.at > 50 * 60 * 1000) {
    const now = Math.floor(Date.now() / 1000);
    const header = b64url(new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
    const claim = b64url(new TextEncoder().encode(JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now, exp: now + 3600,
    })));
    const input = `${header}.${claim}`;
    const key = await crypto.subtle.importKey(
      "pkcs8", pemToDer(sa.private_key),
      { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
    );
    const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(input));
    const assertion = `${input}.${b64url(new Uint8Array(sig))}`;
    const res = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion,
      }),
    });
    if (!res.ok) { console.error("FCM 토큰 발급 실패", await res.text()); return null; }
    fcmTok = { token: (await res.json()).access_token, at: Date.now() };
  }
  return { token: fcmTok.token, projectId: sa.project_id };
}

// image: 저녁 홍보 푸시의 테라피스트 사진 (2026-10-28). Android 알림에 큰 그림으로 붙는다
async function sendFcm(deviceToken: string, title: string, body: string, kind: string, bookingId: string | null, image: string | null = null, providerId: string | null = null) {
  const auth = await getFcmAccessToken();
  if (!auth) return { ok: false, gone: false, error: "FCM_SERVICE_ACCOUNT 가 없습니다" };
  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${auth.projectId}/messages:send`, {
    method: "POST",
    headers: { authorization: `Bearer ${auth.token}`, "content-type": "application/json" },
    body: JSON.stringify({
      message: {
        token: deviceToken,
        notification: image ? { title, body, image } : { title, body },
        data: { kind, booking_id: bookingId ?? "", provider_id: providerId ?? "" },
        android: {
          priority: "HIGH",
          notification: {
            // ★ 이 채널이 소리·헤드업 배너를 정한다. 앱이 같은 id 로 채널을 만들어 두어야 한다.
            channel_id: "massa_booking_v2",
            sound: "massa",   // Android 7.1 이하용. 8.0+ 는 채널이 정한다
            notification_priority: "PRIORITY_MAX",
            // ★ tag 가 없으면 30초마다 반복할 때 알림이 10개 쌓인다 (2026-10-18).
            //   같은 tag 면 덮어쓰면서 다시 알린다. iOS 의 apns-collapse-id 와 같은 역할.
            tag: (bookingId ? `b-${bookingId}` : `k-${kind}`),
          },
        },
      },
    }),
  });
  if (res.ok) return { ok: true, gone: false, error: "" };
  const txt = await res.text();
  // 앱을 지웠거나 토큰이 죽은 경우 — 지운다
  if (res.status === 404 || txt.includes("UNREGISTERED") || txt.includes("INVALID_ARGUMENT")) {
    return { ok: false, gone: true, error: `${res.status} ${txt.slice(0, 200)}` };
  }
  return { ok: false, gone: false, error: `${res.status} ${txt.slice(0, 200)}` };
}

// 예약 알림 제목은 기기 언어로 쓴다(vi·ko·en·zh·ja). 공지는 관리자가 쓴 문장 그대로.
const TITLE: Record<string, Record<string, string>> = {
  booking_new: { vi: "Có lịch đặt mới", ko: "새 예약이 들어왔습니다", en: "New booking received", zh: "您有新的预约", ja: "新しい予約が入りました" },
  booking_confirmed: { vi: "Đã xác nhận đặt lịch", ko: "예약이 확정되었습니다", en: "Your booking is confirmed", zh: "您的预约已确认", ja: "予約が確定しました" },
  // 방문 확인 (2026-12-30): 앞 둘은 손님, 뒤 둘은 마사지사가 받는다
  booking_confirm_ask: { vi: "Kỹ thuật viên đã nhận lịch — hãy xác nhận trong 10 phút", ko: "테라피스트가 수락했어요 — 10분 안에 확인해 주세요", en: "Therapist accepted — please confirm within 10 min", zh: "技师已接受——请在10分钟内确认", ja: "セラピストが承諾しました — 10分以内にご確認ください" },
  booking_unconfirmed: { vi: "Lịch đặt đã hủy vì bạn chưa xác nhận", ko: "방문 확인이 없어 예약이 취소되었습니다", en: "Booking cancelled — it was not confirmed", zh: "因未确认，预约已取消", ja: "確認がなかったため予約がキャンセルされました" },
  booking_visit_ok: { vi: "Khách đã xác nhận — bạn có thể xuất phát", ko: "손님이 확인했습니다 — 출발하셔도 됩니다", en: "Customer confirmed — you can leave now", zh: "客人已确认——可以出发了", ja: "お客様が確認しました — 出発できます" },
  booking_no_confirm: { vi: "Đừng xuất phát — khách không xác nhận nên lịch đã hủy", ko: "출발하지 마세요 — 손님 확인이 없어 취소됐습니다", en: "Do not leave — cancelled, customer did not confirm", zh: "请勿出发——客人未确认，预约已取消", ja: "出発しないでください — お客様の確認がなくキャンセルされました" },
  booking_on_the_way: { vi: "Kỹ thuật viên đang trên đường đến", ko: "테라피스트가 출발했습니다", en: "Your therapist is on the way", zh: "技师正在路上", ja: "セラピストが向かっています" },
  booking_completed: { vi: "Dịch vụ đã hoàn tất. Hãy để lại đánh giá nhé.", ko: "서비스가 완료되었습니다. 평가를 남겨주세요", en: "Your service is complete. Please leave a review.", zh: "服务已完成，请留下评价", ja: "サービスが完了しました。レビューをお願いします" },
  booking_cancelled: { vi: "Đã hủy đặt lịch.", ko: "예약이 취소되었습니다.", en: "Your booking has been cancelled.", zh: "您的预约已取消", ja: "予約がキャンセルされました" },
  booking_cancelled_by_customer: { vi: "Khách đã hủy đặt lịch", ko: "손님이 예약을 취소했습니다", en: "The customer cancelled the booking", zh: "客人取消了预约", ja: "お客様が予約をキャンセルしました" },
  chat: { vi: "Tin nhắn mới", ko: "새 메시지가 왔습니다", en: "New message", zh: "新消息", ja: "新しいメッセージ" },
  chat_first: { vi: "Tin nhắn mới", ko: "새 메시지가 왔습니다", en: "New message", zh: "新消息", ja: "新しいメッセージ" },
  // 친구 초대 보상 (2026-10-29). 홍보(invite_promo)는 DB 가 그 사람 언어로 문구를 넣으므로 여기 없다
  referral_reward: { vi: "Bạn nhận được phiếu giảm 100.000đ nhờ mời bạn bè", ko: "친구 초대 보상 100,000동 쿠폰이 도착했어요", en: "Your 100,000₫ invite reward coupon has arrived", zh: "您的100,000₫邀请奖励优惠券已到账", ja: "100,000₫の招待特典クーポンが届きました" },
  referral_bonus: { vi: "Đã tích lũy 100.000đ thưởng mời bạn", ko: "친구 초대 보상 100,000동이 적립됐어요", en: "100,000₫ invite reward earned", zh: "已累积100,000₫邀请奖励", ja: "招待特典100,000₫が貯まりました" },
  // 마사지사 등록 승인 (2026-11-25). 관리자 화면이 한국어로만 넣어서 베트남 마사지사가 한국어 푸시를 받았다
  approved: { vi: "Đơn đăng ký đã được duyệt", ko: "등록 승인 안내", en: "Your application is approved", zh: "您的申请已通过", ja: "登録が承認されました" },
  // 마사지 끝나는 시각에 완료를 안 누른 마사지사에게 (2026-12-06). 2시간 더 지나면 자동 완료된다
  complete_reminder: { vi: "Buổi massage đã xong? Hãy bấm Hoàn tất", ko: "마사지가 끝났으면 완료를 눌러 주세요", en: "Session finished? Please tap Complete", zh: "按摩结束了吗？请点击完成", ja: "施術は終わりましたか？完了を押してください" },
};
// 본문도 받는 사람 언어로 바꿔 보내는 종류. 여기 없는 종류는 DB 본문 그대로
const BODY: Record<string, Record<string, string>> = {
  booking_confirm_ask: {
    vi: "Bấm “Vâng, mời đến” trong ứng dụng để kỹ thuật viên xuất phát. Nếu không, lịch sẽ bị hủy.",
    ko: "앱에서 ‘네, 와 주세요’를 눌러야 테라피스트가 출발합니다. 누르지 않으면 예약이 취소됩니다.",
    en: "Tap “Yes, please come” in the app so your therapist can leave. Otherwise the booking will be cancelled.",
    zh: "请在应用中点击“好的，请过来”，技师才会出发，否则预约将被取消。",
    ja: "アプリで「はい、来てください」を押すとセラピストが出発します。押さない場合、予約はキャンセルされます。",
  },
  booking_unconfirmed: {
    vi: "Bạn có thể đặt lại trong mục đặt lịch của mình.",
    ko: "‘내 예약’에서 다시 예약하실 수 있어요.",
    en: "You can book again from your bookings list.",
    zh: "您可以在“我的预约”中重新预约。",
    ja: "予約一覧から再度ご予約いただけます。",
  },
  approved: {
    vi: "Chúc mừng! Bạn đã được duyệt và khách hàng có thể đặt lịch với bạn. Hãy bật thông báo để không bỏ lỡ đơn mới.",
    ko: "등록 신청이 승인되었습니다. 이제 고객 목록에 보이며 예약을 받을 수 있어요. 예약을 놓치지 않게 앱에서 알림을 켜 두세요.",
    en: "You're approved! Customers can now book you. Keep notifications on so you don't miss new bookings.",
    zh: "恭喜通过！客人现在可以预约您。请开启通知，以免错过新预约。",
    ja: "承認されました。お客様が予約できるようになりました。通知をオンにしておいてください。",
  },
};

type Noti = { id: string; user_id: string; title: string | null; body: string | null; kind: string; booking_id: string | null; push_tries: number | null; image_url: string | null; provider_id: string | null };
type Tok = { token: string; user_id: string; lang: string; platform: string | null };


// 받을 기기가 없을 때 쓰는 마지막 수단. 베트남어로만 보낸다 — 마사지사는 전원 베트남 사람이다.
const MAIL_SUBJ: Record<string, string> = {
  booking_new: "massa — Có lịch đặt mới đang chờ bạn",
  approved: "massa — Đơn đăng ký của bạn đã được duyệt",
  notice: "massa — Thông báo",
  info: "massa — Thông báo",
  booking_confirmed: "massa — 예약이 확정되었습니다 · Lịch hẹn đã được xác nhận",
  booking_confirm_ask: "massa — 10분 안에 방문을 확인해 주세요 · Vui lòng xác nhận trong 10 phút",
  chat_first: "massa — 새 메시지가 왔습니다 · Bạn có tin nhắn mới",
};
async function emailFallback(db: any, n: Noti): Promise<boolean> {
  if (!RESEND_KEY) return false;
  try {
    const { data: to, error: ue } = await db.rpc("user_email", { p: n.user_id });
    if (ue) { console.error("메일실패: 사용자조회", ue.message); return false; }
    if (!to) { console.error("메일실패: 메일주소 없음", n.user_id); return false; }
    const body = [
      // 손님은 여러 나라 사람이라 방문 확인은 세 언어로 쓴다
      n.kind === "booking_confirm_ask" ? ["vi", "ko", "en"].map((l) => BODY[n.kind][l]).join("\n\n") : BODY[n.kind]?.vi ?? n.body ?? "",
      "",
      "Mở ứng dụng: https://app.massaviet.com",
      "",
      "★ Bạn nhận email này vì tài khoản chưa bật thông báo.",
      // 넘어간다는 경고는 마사지사용(새 예약·승인)에만. 손님에게는 알림 켜기 안내만 (2026-10-22)
      ["booking_new", "approved"].includes(n.kind)
        ? "Hãy mở ứng dụng và bật thông báo — nếu không, đơn mới sẽ chuyển cho người khác."
        : "Hãy bật thông báo trong ứng dụng để nhận tin ngay. · 앱에서 알림을 켜면 바로 받을 수 있어요.",
      "",
      "massa",
    ].join("\n");
    const r = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: `Bearer ${RESEND_KEY}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        from: MAIL_FROM,
        to: [to],
        subject: MAIL_SUBJ[n.kind] ?? "massa — Thông báo",
        text: body,
      }),
    });
    if (!r.ok) console.error("메일실패: Resend", r.status, (await r.text()).slice(0, 300));
    return r.ok;
  } catch (e) { console.error("메일실패: 예외", String(e).slice(0, 300)); return false; }
}

Deno.serve(async (req) => {
  if (!NOTIFY_SECRET || req.headers.get("x-notify-secret") !== NOTIFY_SECRET) return json({ error: "unauthorized" }, 401);
  // 보낼 수단이 하나도 없으면 claim 하기 전에 멈춘다(알림이 조용히 사라지지 않게).
  const jwt = await getApnsJwt();          // 없으면 아이폰만 못 보낸다 — 웹푸시는 계속 간다
  if (!jwt && !VAPID_PRIVATE && !FCM_SA) {
    return json({ error: "APNs·VAPID·FCM 키가 모두 없습니다 — 보낼 수단이 없습니다" }, 500);
  }

  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: notis, error } = await db.rpc("claim_unpushed_notifications").returns<Noti[]>();
  if (error) return json({ error: error.message }, 500);
  if (!notis.length) return json({ ok: true, claimed: 0 });

  const users = [...new Set(notis.map((n) => n.user_id))];
  const { data: toks, error: e2 } = await db.from("push_tokens").select("token, user_id, lang, platform").in("user_id", users).returns<Tok[]>();
  if (e2) return json({ error: e2.message }, 500);

  let sent = 0, removed = 0, noDevice = 0, emailed = 0;
  const errors: string[] = [];
  for (const n of notis) {
    const mine = toks.filter((x) => x.user_id === n.user_id);
    // ★ 받을 기기가 없으면 '보냄'으로 두지 않는다. 예전에는 그대로 두어서
    //   아무에게도 안 갔는데 전부 발송된 것처럼 보였다 (2026-10-18 수정).
    if (!mine.length) {
      noDevice++;
      // 기기가 없으면 메일로 대신 보낸다. 재시도마다 보내면 스팸이 되므로 첫 시도에만.
      let res = "no_device";
      if ((n.push_tries ?? 1) <= 1 && ["booking_new", "approved", "notice", "info", "booking_confirmed", "booking_confirm_ask", "chat_first"].includes(n.kind)) {
        const ok = await emailFallback(db, n);
        if (ok) emailed++;
        res = ok ? "no_device+emailed" : "no_device+email_failed";
      }
      await db.from("notifications").update({ push_result: res }).eq("id", n.id);
      continue;
    }
    let okAny = false;
    const errs: string[] = [];
    for (const t of mine) {
      const lang = ["vi", "ko", "zh", "ja"].includes(t.lang) ? t.lang : "en";
      const title = TITLE[n.kind]?.[lang] ?? n.title ?? "massa";
      const body = BODY[n.kind]?.[lang] ?? n.body ?? "";
      const r = t.platform === "web"
        ? await sendWebPush(t.token)
        : t.platform === "android"
        ? await sendFcm(t.token, title, body, n.kind, n.booking_id, n.image_url, n.provider_id)
        : jwt
        ? await sendApns(jwt, t.token, title, body, n.kind, n.booking_id, n.provider_id, n.image_url)
        : { ok: false, gone: false, error: "APNs 키 없음" };
      if (r.ok) { sent++; okAny = true; }
      else if (r.gone) { removed++; await db.from("push_tokens").delete().eq("token", t.token); }
      if (r.error) { errs.push(r.error.slice(0, 300)); errors.push(r.error.slice(0, 300)); }
    }
    await db.from("notifications")
      .update({ push_result: okAny ? "sent" : `failed: ${errs.join(" | ").slice(0, 300)}` })
      .eq("id", n.id);
  }
  return json({ ok: true, claimed: notis.length, sent, removed, noDevice, emailed, errors: errors.slice(0, 3) });
});
