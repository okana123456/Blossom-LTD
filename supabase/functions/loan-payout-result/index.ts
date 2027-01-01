// M-Pesa reports here whether a loan payout went through. Only a confirmed payout makes the loan active.
import { createClient } from "npm:@supabase/supabase-js@2";
const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
Deno.serve(async (req) => {
  const secret = Deno.env.get("CALLBACK_TOKEN"), q = new URL(req.url).searchParams;
  if (!secret || q.get("token") !== secret) return Response.json({ ResultCode: 1 }, { status: 403 });
  let r; try { r = (await req.json()).Result; } catch { /* handled below */ }
  if (!r?.OriginatorConversationID) return Response.json({ ResultCode: 1 }, { status: 400 });
  const status = q.get("timeout") ? "unknown" : Number(r.ResultCode) === 0 ? "paid" : "failed";
  const { error } = await db.rpc("bl_payout_update", { p_id: r.OriginatorConversationID, p_conversation: r.ConversationID ?? null, p_status: status, p_receipt: status === "paid" ? r.TransactionID : null, p_detail: r.ResultDesc ?? "" });
  if (error) { console.error("Payout result not stored", r.OriginatorConversationID, error.message); return Response.json({ ResultCode: 1 }, { status: 500 }); }
  return Response.json({ ResultCode: 0, ResultDesc: "Received" });
});
