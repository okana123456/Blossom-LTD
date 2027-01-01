# Empower to Blossom Ltd

Lending, savings and group management system. Separate from Wamama: its own database, website and repository.

## Go live
1. Create a **new** Supabase project. In SQL Editor, run `supabase/01-blossom-setup.sql` once.
2. Authentication > Users > Add user: create the administrator's sign-in. Then in SQL Editor run
   `select bl_make_admin('their@email', 'Their Name');`
   In Authentication, turn off **Confirm email** in the Email sign-in settings, or connect an SMTP email service first:
   Supabase's built-in email does not reach client staff. Password-reset emails also need SMTP.
3. Put the project URL and **publishable** key in `config.js`.
4. Put this folder in a new GitHub repository. In Cloudflare Pages or Vercel: build `node scripts/build.cjs`, output `dist`.
5. Supabase > Authentication > URL Configuration: add the website address as Site URL and redirect URL.
6. Sign in, open Settings > Loan products, and enter the **Advance Loan interest rate**. Advance applications are blocked until then.

## Loan rules
| Product | Amount (KES) | Interest per month | Term | Processing fee |
|---|---|---|---|---|
| Jikuze | 5,000 to 14,999 | 4% | 1 to 12 months | 200 |
| Biashara | 15,000 and above | 2.75% | from 1 month, maximum not given (system limit 60) | 2% |
| Advance | 1,000 to 20,000 | not given | 1 to 3 months | 200; 2% from 15,000 |

Registration is KES 600. Interest is flat on the original amount, as in Wamama. Interest and percentage fees round to the nearest shilling;
instalments round up and the last one is adjusted. Repayments can be monthly, or weekly at four per month.
Anything paid above a loan's balance goes to the member's savings.

## Branches
Settings > Branches adds branches. Each group belongs to one branch; its members, loans and savings follow it.
Administrators pick a branch at the top of any screen and every tab follows. A branch manager or supervisor sees only their branch; a loan officer sees their own groups in it.
Unmatched Paybill payments have no member yet, so they show under every branch. Settings are shared by all branches.
A database set up before branches replaced teams needs `supabase/02-branches-replace-teams.sql` once.

## Who approves
Administrators assign approvals to named people in Staff & Permissions > Assign: groups and members, savings and repayments, loans, disbursement.
Everyone else, branch managers included, can record but not approve. Administrators can always approve.
Refunds, savings to loan, member exit and changes to approved entries need a branch manager who is assigned savings and repayments, or an administrator.

## Passwords
Every password box has a Show button. Staff can change their own password from their profile. If someone is locked out, an administrator opens
Staff & Permissions > ... > Reset password. "Forgot password" emails need an SMTP service connected in Supabase.

## Correcting mistakes
- **Waiting entries:** the person who recorded them, or an approver, can edit or delete them.
- **Approved entries:** an administrator, or a branch manager assigned to approve savings and repayments, can edit or delete them with a reason. Balances are corrected at once.
- **Paybill payments:** use Undo match in Paybill Payments.
- **Members with savings or loans** cannot be deleted. Use Member exit: savings clear the loans, then the rest is refunded or the shortfall collected.
- Deleted records leave every total and list but stay in the database and Audit Log.

## M-Pesa (optional, after go-live)
Deploy the three functions in `supabase/functions`, keeping the `verify_jwt` settings in `supabase/config.toml`.
Set these secrets in Supabase, never in the repository: `CALLBACK_TOKEN` (a long random value), `PAYBILL`, `APP_ORIGIN` (the website address),
`DARAJA_CONSUMER_KEY`, `DARAJA_CONSUMER_SECRET`, `B2C_SHORTCODE`, `B2C_INITIATOR`, `B2C_SECURITY_CREDENTIAL`; `DARAJA_ENV=sandbox` while testing.

- **Payments in (4182179):** register `https://PROJECT.supabase.co/functions/v1/paybill-c2b?token=TOKEN` as the C2B confirmation URL,
  and the same address with `&step=validate` as the validation URL. A Paybill has one registered address, so check that no other system uses it first.
- **Loans out:** the shortcode needs B2C enabled by Safaricom. Test in the sandbox, then switch on "Send loans by M-Pesa" in Settings.
  Until then staff send the money themselves and record the transaction code.

## Data use (egress)
A device downloads the records once, then fetches only what changed. The copy on the device is encrypted; signing out removes the key,
so staff can sign out freely. The last 35 days of savings and repayments load first; older periods load when someone asks for them.

## Tests
`node tests/rules.test.cjs` checks the lending rules. `tests/database.test.cjs` and `tests/operations.test.cjs` each need an empty local Postgres (and `npm i pg`).
When changing `app.js`, `pages.js`, `rules.js` or `styles.css`, raise the `?v=` number in `index.html`.
