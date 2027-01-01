// Sends an approved loan to the member by M-Pesa (B2C). The database reserves the payout first,
// so one loan can never be sent twice. An unclear answer is held for a person to check; it is never retried.
import { createClient } from "npm:@supabase/supabase-js@2";
const env = (k: string) => Deno.env.get(k) ?? "";
const cors = { "Access-Control-Allow-Origin": env("APP_ORIGIN") || "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info", Vary: "Origin" };
const out = (body: unknown, status = 200) => Response.json(body, { status, headers: cors });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const need = ["DARAJA_CONSUMER_KEY", "DARAJA_CONSUMER_SECRET", "B2C_SHORTCODE", "B2C_INITIATOR", "B2C_SECURITY_CREDENTIAL", "CALLBACK_TOKEN"];
  if (need.some((k) => !env(k))) return out({ error: "M-Pesa payouts are not set up yet. Send the money yourself and record the code." }, 503);
  let body: { loan_id?: string; fee_method?: string };
  try { body = await req.json(); } catch { return out({ error: "Invalid request." }, 400); }

  const host = env("DARAJA_ENV") === "sandbox" ? "https://sandbox.safaricom.co.ke" : "https://api.safaricom.co.ke";
  // Sign in to M-Pesa before reserving anything, so a wrong key changes nothing.
  let token = "";
  try {
    const r = await fetch(`${host}/oauth/v1/generate?grant_type=client_credentials`, { headers: { Authorization: "Basic " + btoa(`${env("DARAJA_CONSUMER_KEY")}:${env("DARAJA_CONSUMER_SECRET")}`) } });
    token = (await r.json()).access_token ?? "";
  } catch { /* handled below */ }
  if (!token) return out({ error: "M-Pesa sign-in failed. Nothing was sent." }, 502);

  const user = createClient(env("SUPABASE_URL"), env("SUPABASE_ANON_KEY"), { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } });
  const { data: p, error } = await user.rpc("bl_payout_begin", { p_loan: body.loan_id, p_fee_method: body.fee_method });
  if (error) return out({ error: error.message }, 400);

  const db = createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"));
  const mark = async (status: string, detail: string, conversation: string | null = null) => {
    const { error } = await db.rpc("bl_payout_update", { p_id: p.id, p_conversation: conversation, p_status: status, p_receipt: null, p_detail: detail });
    if (error) console.error("Payout status not stored", p.id, status, error.message);
  };
  const back = `${env("SUPABASE_URL")}/functions/v1/loan-payout-result?token=${encodeURIComponent(env("CALLBACK_TOKEN"))}`;
  let res: Response, j: Record<string, string>;
  try {
    res = await fetch(`${host}/mpesa/b2c/v3/paymentrequest`, { method: "POST", headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" }, body: JSON.stringify({
      OriginatorConversationID: p.id, InitiatorName: env("B2C_INITIATOR"), SecurityCredential: env("B2C_SECURITY_CREDENTIAL"), CommandID: "BusinessPayment",
      Amount: Math.round(Number(p.amount)), PartyA: env("B2C_SHORTCODE"), PartyB: p.phone, Remarks: `Loan ${p.code}`, Occassion: p.code, QueueTimeOutURL: `${back}&timeout=1`, ResultURL: back }) });
    j = await res.json();
  } catch {
    await mark("unknown", "No clear answer from M-Pesa");
    return out({ error: "M-Pesa gave no clear answer. Check the M-Pesa statement before doing anything else." }, 502);
  }
  if (res.ok && j.ResponseCode === "0") { await mark("sent", "Accepted by M-Pesa", j.ConversationID); return out({ ok: true }); }
  if (res.status >= 400 && res.status < 500 && j.errorCode) { await mark("failed", j.errorMessage ?? "Rejected"); return out({ error: `M-Pesa refused: ${j.errorMessage}. Nothing was sent.` }, 400); }
  await mark("unknown", j.errorMessage ?? j.ResponseDescription ?? "Unclear answer");
  return out({ error: "M-Pesa gave no clear answer. Check the M-Pesa statement before doing anything else." }, 502);
});
