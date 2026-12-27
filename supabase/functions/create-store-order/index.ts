import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigins = new Set(["https://idsservice.lovable.app"]);

function response(body: unknown, status: number, origin: string | null) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": origin && allowedOrigins.has(origin) ? origin : "null",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
      "Vary": "Origin",
    },
  });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (req.method === "OPTIONS") {
    if (!origin || !allowedOrigins.has(origin)) return response({ error: "Origin not allowed." }, 403, origin);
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
    return response({ error: "Origin or method not allowed." }, 403, origin);
  }

  try {
    const body = await req.json();
    const productId = typeof body?.productId === "string" ? body.productId : "";
    const name = typeof body?.name === "string" ? body.name.trim() : "";
    const email = typeof body?.email === "string" ? body.email.trim().toLowerCase() : "";
    const phone = typeof body?.phone === "string" ? body.phone.trim() : "";
    const address = typeof body?.address === "string" ? body.address.trim() : "";
    const notes = typeof body?.notes === "string" ? body.notes.trim() : "";

    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(productId)) {
      return response({ error: "Produto inválido." }, 400, origin);
    }
    if (name.length < 2 || name.length > 160 || phone.length < 7 || phone.length > 40 ||
        address.length > 300 || notes.length > 1000 ||
        (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))) {
      return response({ error: "Verifique o nome, telefone, e-mail e dados de entrega." }, 400, origin);
    }

    const url = Deno.env.get("SUPABASE_URL");
    const secretKeysRaw = Deno.env.get("SUPABASE_SECRET_KEYS");
    const secretKey = secretKeysRaw
      ? JSON.parse(secretKeysRaw).default
      : Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !secretKey) return response({ error: "Serviço de encomendas não configurado." }, 503, origin);

    const admin = createClient(url, secretKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await admin.rpc("create_store_order", {
      p_product_id: productId,
      p_customer_name: name,
      p_customer_email: email || null,
      p_customer_phone: phone,
      p_delivery_address: address,
      p_notes: notes,
    });

    if (error) {
      const message = error.message || "";
      if (message.includes("PRODUCT_OUT_OF_STOCK")) {
        return response({ error: "Este produto está temporariamente sem stock. Contacte a nossa equipa." }, 409, origin);
      }
      if (message.includes("PRODUCT_NOT_AVAILABLE")) {
        return response({ error: "Este produto já não está disponível." }, 404, origin);
      }
      if (message.includes("INVALID_")) {
        return response({ error: "Os dados da encomenda não são válidos." }, 400, origin);
      }
      console.error("Could not create store order:", message);
      return response({ error: "Não foi possível registar a encomenda. Tente novamente." }, 500, origin);
    }

    const order = Array.isArray(data) ? data[0] : data;
    if (!order?.order_id || !order?.order_number) {
      return response({ error: "A encomenda não foi confirmada. Contacte a IDS SERVICE." }, 500, origin);
    }
    return response({
      success: true,
      orderId: order.order_id,
      orderNumber: order.order_number,
      total: Number(order.total),
      currency: "MZN",
      paymentStatus: "unpaid",
      message: "Pedido registado. A equipa irá confirmar o pagamento e a entrega pelo WhatsApp.",
    }, 200, origin);
  } catch (error) {
    console.error("Invalid store order request:", error);
    return response({ error: "Pedido inválido." }, 400, origin);
  }
});
