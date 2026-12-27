// 예약 채팅 메시지·예약 장소 번역 — 그 대화(예약)의 손님·담당 마사지사만 호출. 파파고 우선, 실패하면 구글 번역(admin-translate 와 같은 순서)
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200) =>
  new Response(JSON.stringify(b), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

// 앱 화면 언어 → 번역기 언어 코드
const TARGETS: Record<string, string> = { ko: "ko", vi: "vi", en: "en", zh: "zh-CN", ja: "ja" };

async function papago(text: string, target: string): Promise<string | null> {
  const id = Deno.env.get("PAPAGO_CLIENT_ID");
  const secret = Deno.env.get("PAPAGO_CLIENT_SECRET");
  if (!id || !secret) return null;
  try {
    const r = await fetch("https://papago.apigw.ntruss.com/nmt/v1/translation", {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-ncp-apigw-api-key-id": id, "x-ncp-apigw-api-key": secret },
      body: JSON.stringify({ source: "auto", target, text }),
      signal: AbortSignal.timeout(5000),
    });
    if (!r.ok) return null;
    return (await r.json())?.message?.result?.translatedText ?? null;
  } catch { return null; }
}

async function google(text: string, target: string): Promise<string | null> {
  const key = Deno.env.get("GOOGLE_TRANSLATE_API_KEY");
  if (!key) return null;
  try {
    const r = await fetch(`https://translation.googleapis.com/language/translate/v2?key=${key}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ q: text, target, format: "text" }),
      signal: AbortSignal.timeout(5000),
    });
    if (!r.ok) return null;
    return (await r.json())?.data?.translations?.[0]?.translatedText ?? null;
  } catch { return null; }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_KEY")!,
  );
  const { data: u } = await admin.auth.getUser(token);
  if (!u?.user) return json({ error: "unauthorized" }, 401);

  let body: { message_id?: unknown; booking_id?: unknown; target?: unknown } = {};
  try { body = await req.json(); } catch { return json({ error: "bad json" }, 400); }
  const target = TARGETS[String(body.target)] ?? "vi";

  // 예약 장소(손으로 적은 호텔명·주소)를 마사지사 언어로 (2026-12-27). 그 예약의 손님·담당 마사지사만
  if (body.booking_id) {
    const { data: b } = await admin.from("bookings")
      .select("hotel_name, address, customer_id, provider_id").eq("id", String(body.booking_id)).maybeSingle();
    if (!b) return json({ error: "not found" }, 404);
    let mine = b.customer_id === u.user.id;
    if (!mine) {
      const { data: pr } = await admin.from("providers").select("profile_id, owner_id").eq("id", b.provider_id).maybeSingle();
      mine = !!pr && (pr.profile_id === u.user.id || pr.owner_id === u.user.id);
    }
    if (!mine) return json({ error: "forbidden" }, 403);
    // 호텔명만 번역한다. 주소는 구글이 준 베트남어라 번역기에 넣으면 성조가 깨졌다(시험에서 확인)
    const src = String(b.hotel_name || b.address || "").normalize("NFC").slice(0, 500);
    if (!src) return json({ translated: "" });
    const out = (await papago(src, target)) ?? (await google(src, target));
    if (!out) return json({ error: "translate failed" }, 502);
    return json({ translated: out });
  }
  const { data: m } = await admin.from("messages")
    .select("body, customer_id, provider_id").eq("id", String(body.message_id ?? "")).maybeSingle();
  if (!m) return json({ error: "not found" }, 404);

  // 대화 당사자인가: 손님 본인, 또는 그 마사지사 계정(본인·소유자)
  let ok = m.customer_id === u.user.id;
  if (!ok) {
    const { data: pr } = await admin.from("providers").select("profile_id, owner_id").eq("id", m.provider_id).maybeSingle();
    ok = !!pr && (pr.profile_id === u.user.id || pr.owner_id === u.user.id);
  }
  if (!ok) return json({ error: "forbidden" }, 403);

  const text = String(m.body).slice(0, 1000);
  const translated = (await papago(text, target)) ?? (await google(text, target));
  if (!translated) return json({ error: "translate failed" }, 502);
  return json({ translated });
});
