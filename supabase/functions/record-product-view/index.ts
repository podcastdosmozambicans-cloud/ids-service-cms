import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigins = new Set(["https://idsservice.lovable.app"]);

function json(body: unknown, status: number, origin: string | null) {
  const allowedOrigin = origin && allowedOrigins.has(origin) ? origin : "null";
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": allowedOrigin,
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
      "Vary": "Origin",
    },
  });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (req.method === "OPTIONS") {
    if (!origin || !allowedOrigins.has(origin)) return json({ error: "Origin not allowed." }, 403, origin);
    return new Response("ok", {
      status: 204,
      headers: {
        "Access-Control-Allow-Origin": origin,
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
        "Vary": "Origin",
      },
    });
  }
  if (req.method !== "POST" || !origin || !allowedOrigins.has(origin)) {
    return json({ error: "Origin or method not allowed." }, 403, origin);
  }

  try {
    const body = await req.json();
    const productId = typeof body?.productId === "string" ? body.productId : "";
    const visitorId = typeof body?.visitorId === "string" ? body.visitorId : "";
    if (
      !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(productId) ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(visitorId)
    ) return json({ error: "Invalid product view." }, 400, origin);

    const url = Deno.env.get("SUPABASE_URL");
    const secretKeysRaw = Deno.env.get("SUPABASE_SECRET_KEYS");
    const secretKey = secretKeysRaw
      ? JSON.parse(secretKeysRaw).default
      : Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !secretKey) return json({ error: "Analytics service is not configured." }, 503, origin);

    const admin = createClient(url, secretKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: product, error: productError } = await admin
      .from("cms_products")
      .select("id")
      .eq("id", productId)
      .eq("status", "active")
      .maybeSingle();
    if (productError) {
      console.error("Could not validate product:", productError.message);
      return json({ error: "Could not validate product." }, 500, origin);
    }
    if (!product) return json({ error: "Product is not available." }, 404, origin);

    const digest = await crypto.subtle.digest(
      "SHA-256",
      new TextEncoder().encode("ids-service-product-view:" + visitorId),
    );
    const visitorHash = Array.from(new Uint8Array(digest))
      .map((byte) => byte.toString(16).padStart(2, "0"))
      .join("");
    const viewDay = new Intl.DateTimeFormat("en-CA", {
      timeZone: "Africa/Maputo",
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
    }).format(new Date());

    const { error: insertError } = await admin
      .from("cms_product_views")
      .upsert(
        { product_id: productId, visitor_hash: visitorHash, view_day: viewDay },
        { onConflict: "product_id,visitor_hash,view_day", ignoreDuplicates: true },
      );
    if (insertError) {
      console.error("Could not record product view:", insertError.message);
      return json({ error: "Could not record product view." }, 500, origin);
    }

    return json({ success: true }, 200, origin);
  } catch (error) {
    console.error("Invalid product view request:", error);
    return json({ error: "Invalid request." }, 400, origin);
  }
});
