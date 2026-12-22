import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return new Response(JSON.stringify({ error: "Método não permitido." }), {
    status: 405, headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

  const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
  if (!token) return new Response(JSON.stringify({ error: "Sessão não autenticada." }), {
    status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

  const url = Deno.env.get("SUPABASE_URL")!;
  const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const caller = createClient(url, anon, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await caller.auth.getUser(token);
  if (authError || !authData.user) return new Response(JSON.stringify({ error: "Sessão inválida ou expirada." }), {
    status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

  const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
  const user = authData.user;
  const { data: roleRow } = await admin.from("cms_team_members")
    .select("role,status").eq("user_id", user.id).maybeSingle();
  let allowed = roleRow
    ? roleRow.role === "admin" && roleRow.status === "active"
    : false;
  if (!roleRow && user.email) {
    const { data } = await admin.from("cms_admins").select("email")
      .eq("email", user.email.toLowerCase()).maybeSingle();
    allowed = Boolean(data);
  }
  if (!allowed) return new Response(JSON.stringify({ error: "Apenas administradores podem convidar membros." }), {
    status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

  let body: { email?: string; role?: string; full_name?: string };
  try { body = await req.json(); } catch {
    return new Response(JSON.stringify({ error: "Pedido inválido." }), {
      status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
  const email = String(body.email || "").trim().toLowerCase();
  const role = String(body.role || "");
  const fullName = String(body.full_name || "").trim();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || !["admin", "editor", "manager"].includes(role)) {
    return new Response(JSON.stringify({ error: "Indique um e-mail válido e um perfil autorizado." }), {
      status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
  if (email === user.email?.toLowerCase()) return new Response(JSON.stringify({ error: "Não pode convidar a própria conta." }), {
    status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

  const { data: invitation, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
    redirectTo: "https://podcastdosmozambicans-cloud.github.io/ids-service-cms/",
    data: { full_name: fullName, cms_role: role },
  });
  if (inviteError) return new Response(JSON.stringify({ error: inviteError.message }), {
    status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

  const { error: memberError } = await admin.from("cms_team_members").upsert({
    user_id: invitation.user?.id ?? null,
    email, full_name: fullName, role,
    status: invitation.user?.email_confirmed_at ? "active" : "invited",
    invited_by: user.id, invited_at: new Date().toISOString(), updated_at: new Date().toISOString(),
  }, { onConflict: "email" });
  if (memberError) return new Response(JSON.stringify({
    error: "Convite enviado, mas não foi possível registar o perfil: " + memberError.message,
  }), { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } });

  return new Response(JSON.stringify({ success: true, message: "Convite enviado para " + email + ".", email, role }), {
    status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
});
