// Receives customer payments to the Paybill. Register this address with Safaricom (C2B confirmation):
//   https://<project>.supabase.co/functions/v1/paybill-c2b?token=<CALLBACK_TOKEN>
import { createClient } from "npm:@supabase/supabase-js@2";
const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const reply = (code: number, text: string, status = 200) => Response.json({ ResultCode: code, ResultDesc: text }, { status });

Deno.serve(async (req) => {
  const secret = Deno.env.get("CALLBACK_TOKEN"), url = new URL(req.url);
  if (!secret || url.searchParams.get("token") !== secret) return reply(1, "Not allowed", 403);
  if (url.searchParams.get("step") === "validate") return reply(0, "Accepted");
  let b: Record<string, string>;
  try { b = await req.json(); } catch { return reply(1, "Invalid", 400); }
  const paybill = Deno.env.get("PAYBILL") ?? "4182179";
  if (String(b.BusinessShortCode) !== paybill || !b.TransID || !(Number(b.TransAmount) > 0) || !/^\d{14}$/.test(String(b.TransTime))) return reply(1, "Invalid", 400);
  const { error } = await db.rpc("bl_paybill_receive", { p: {
    trans_id: b.TransID, amount: b.TransAmount, account: b.BillRefNumber ?? "", phone: b.MSISDN ?? "", time: String(b.TransTime),
    name: [b.FirstName, b.MiddleName, b.LastName].filter(Boolean).join(" "),
  } });
  if (error) { console.error("Payment not stored", b.TransID, error.message); return reply(1, "Try again", 500); }
  return reply(0, "Received");
});
