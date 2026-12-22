import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigins = new Set(["https://idsservice.lovable.app"]);

function corsHeaders(origin: string | null) {
  return {
    "Access-Control-Allow-Origin": origin && allowedOrigins.has(origin) ? origin : "null",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
    "Vary": "Origin",
  };
}

function json(body: unknown, status: number, headers: Record<string, string>) {
  return new Response(JSON.stringify(body), { status, headers: { ...headers, "Content-Type": "application/json" } });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  const headers = corsHeaders(origin);
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  if (req.method !== "POST" || !origin || !allowedOrigins.has(origin)) return json({ error: "Origin or method not allowed." }, 403, headers);
  try {
    const body = await req.json();
    const sessionId = typeof body?.sessionId === "string" ? body.sessionId : "";
    const pagePath = typeof body?.path === "string" ? body.path : "";
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(sessionId) || !pagePath.startsWith("/") || pagePath.startsWith("//") || pagePath.length > 180 || /[?#]/.test(pagePath)) {
      return json({ error: "Invalid analytics event." }, 400, headers);
    }
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const secretKeysRaw = Deno.env.get("SUPABASE_SECRET_KEYS");
    const secretKey = secretKeysRaw ? JSON.parse(secretKeysRaw).default : Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !secretKey) return json({ error: "Analytics service is not configured." }, 503, headers);
    const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("ids-service-visitor:" + sessionId));
    const visitorHash = Array.from(new Uint8Array(digest)).map((byte) => byte.toString(16).padStart(2, "0")).join("");
    const admin = createClient(supabaseUrl, secretKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { error } = await admin.from("cms_visitor_events").upsert(
      { visitor_hash: visitorHash, page_path: pagePath, visit_day: new Date().toISOString().slice(0, 10) },
      { onConflict: "visitor_hash,page_path,visit_day", ignoreDuplicates: true },
    );
    if (error) {
      console.error("Could not record visitor event:", error.message);
      return json({ error: "Could not record visitor event." }, 500, headers);
    }
    return new Response(null, { status: 204, headers });
  } catch (error) {
    console.error("Invalid visitor event:", error);
    return json({ error: "Invalid request." }, 400, headers);
  }
});
