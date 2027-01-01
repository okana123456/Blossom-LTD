-- Empower to Blossom Ltd: complete database for a NEW, EMPTY Supabase project.
-- Run once in the Supabase SQL Editor. Never run it in the Wamama project.
begin;

create sequence bl_loan_seq;

create table bl_branches(
  id uuid primary key default gen_random_uuid(), name text not null, location text, phone text,
  email text, manager_name text, address text, notes text,
  status text not null default 'active' check(status in('active','closed')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create unique index bl_branches_name on bl_branches(lower(name));
insert into bl_branches(name) values('Main Branch');

create table bl_staff(
  id uuid primary key default gen_random_uuid(), auth_user_id uuid unique,
  full_name text not null, email text not null unique, phone text,
  role text not null check(role in('ceo','admin','branch_manager','supervisor','loan_officer')),
  branch_id uuid references bl_branches,   -- empty = works across all branches
  status text not null default 'active' check(status in('active','inactive')),
  perms jsonb not null default '{"record_savings":true,"record_repayments":true,"submit_loans":true}',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table bl_settings(
  id int primary key default 1 check(id=1), business_name text not null default 'Empower to Blossom Ltd',
  paybill_number text not null default '4182179', receipt_footer text default 'Thank you for growing with us.',
  registration_fee numeric(12,2) not null default 600 check(registration_fee>=0),
  savings_threshold numeric(12,2) not null default 0 check(savings_threshold>=0),
  payouts_enabled boolean not null default false,
  updated_at timestamptz not null default now());
insert into bl_settings default values;

-- fee = amount >= fee_pct_from ? amount * fee_pct% : fee_flat
create table bl_products(
  code text primary key, name text not null, sort int not null,
  min_amount numeric(12,2) not null check(min_amount>0), max_amount numeric(12,2),
  monthly_rate numeric(7,4) check(monthly_rate>=0),          -- null = not set, loans blocked
  min_months int not null default 1 check(min_months>0), max_months int check(max_months<=60),
  fee_flat numeric(12,2) not null default 0 check(fee_flat>=0),
  fee_pct numeric(7,4) not null default 0 check(fee_pct>=0), fee_pct_from numeric(12,2),
  active boolean not null default true, updated_at timestamptz not null default now(),
  check(max_amount is null or max_amount>=min_amount), check(max_months is null or max_months>=min_months));
insert into bl_products(code,name,sort,min_amount,max_amount,monthly_rate,min_months,max_months,fee_flat,fee_pct,fee_pct_from) values
 ('jikuze','Jikuze Loan',1,5000,14999,4,1,12,200,0,null),
 ('biashara','Biashara Loan',2,15000,null,2.75,1,null,0,2,0),
 ('advance','Advance Loan',3,1000,20000,null,1,3,200,2,15000);

create table bl_groups(
  id uuid primary key default gen_random_uuid(), branch_id uuid not null references bl_branches, group_number int not null, name text not null,
  meeting_day text, meeting_time text, meeting_location text, chairman_name text, chairman_phone text,
  treasurer_name text, treasurer_phone text, officer_id uuid references bl_staff,
  status text not null default 'pending' check(status in('pending','active','inactive','deleted')),
  created_by uuid references bl_staff, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create unique index bl_groups_number on bl_groups(branch_id,group_number) where status<>'deleted';
create unique index bl_groups_name on bl_groups(branch_id,lower(name)) where status<>'deleted';

create table bl_members(
  id uuid primary key default gen_random_uuid(), full_name text not null, national_id text not null,
  phone text not null, date_of_birth date, gender text, email text, address text, nearest_town text,
  occupation text, employer text, income_estimate numeric(12,2), group_id uuid not null references bl_groups,
  next_of_kin jsonb not null default '[]', registration_fee numeric(12,2) not null, reg_fee_paid boolean not null default false,
  registered_on date not null, savings_balance numeric(14,2) not null default 0 check(savings_balance>=0),
  status text not null default 'pending' check(status in('pending','active','inactive','exited','deleted')),
  exited_on date, exit_reason text,
  created_by uuid references bl_staff, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create unique index bl_members_national_id on bl_members(national_id) where status<>'deleted';

create table bl_loans(
  id uuid primary key default gen_random_uuid(), code text not null unique default 'BL-'||lpad(nextval('bl_loan_seq')::text,5,'0'),
  op_id uuid not null unique, member_id uuid not null references bl_members, group_id uuid not null references bl_groups,
  product_code text not null references bl_products, product_name text not null,
  principal numeric(12,2) not null, months int not null, frequency text not null check(frequency in('monthly','weekly')),
  periods int not null, monthly_rate numeric(7,4) not null, interest numeric(12,2) not null,
  total_payable numeric(12,2) not null, installment numeric(12,2) not null, processing_fee numeric(12,2) not null,
  purpose text, status text not null default 'pending'
    check(status in('pending','approved','paying_out','active','completed','defaulted','rejected','cancelled','deleted')),
  paid numeric(12,2) not null default 0, paid_interest numeric(12,2) not null default 0,
  fee_method text check(fee_method in('deducted','upfront')), amount_disbursed numeric(12,2),
  disburse_method text, disburse_reference text, start_date date, end_date date, closed_on date,
  applied_on date not null, applied_by uuid references bl_staff, approved_by uuid references bl_staff, approved_at timestamptz,
  disbursed_by uuid references bl_staff, notes text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check(paid between 0 and total_payable), check(paid_interest between 0 and interest));

create table bl_meetings(
  id uuid primary key, group_id uuid not null references bl_groups, meeting_date date not null,
  absent uuid[] not null default '{}', recorded_by uuid references bl_staff, result jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table bl_repayments(
  id uuid primary key default gen_random_uuid(), op_id uuid not null unique, loan_id uuid not null references bl_loans,
  member_id uuid not null references bl_members, group_id uuid not null references bl_groups,
  amount numeric(12,2) not null check(amount>0), applied numeric(12,2) not null default 0,
  principal numeric(12,2) not null default 0, interest numeric(12,2) not null default 0, excess numeric(12,2) not null default 0,
  balance_after numeric(12,2), paid_on date not null, method text not null default 'Cash', reference text,
  status text not null default 'pending' check(status in('pending','approved','rejected','voided')), reason text,
  recorded_by uuid references bl_staff, reviewed_by uuid references bl_staff, reviewed_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table bl_savings(
  id uuid primary key default gen_random_uuid(), op_id uuid not null unique, member_id uuid not null references bl_members,
  group_id uuid not null references bl_groups, kind text not null check(kind in('deposit','withdrawal','excess','offset')),   -- offset = savings used to pay a loan
  amount numeric(12,2) not null check(amount<>0), saved_on date not null, method text not null default 'Cash', reference text,
  repayment_id uuid references bl_repayments,
  status text not null default 'pending' check(status in('pending','approved','rejected','voided')), reason text,
  recorded_by uuid references bl_staff, reviewed_by uuid references bl_staff, reviewed_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check((kind in('withdrawal','offset'))=(amount<0)));

create table bl_fees(
  id uuid primary key default gen_random_uuid(), member_id uuid not null references bl_members, loan_id uuid references bl_loans,
  group_id uuid not null references bl_groups, kind text not null check(kind in('registration','processing')),
  amount numeric(12,2) not null check(amount>=0), paid_on date not null, method text not null, reference text,
  recorded_by uuid references bl_staff, voided boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create unique index on bl_fees(member_id) where kind='registration' and not voided;
create unique index on bl_fees(loan_id) where kind='processing' and not voided;
create unique index bl_loans_one_application on bl_loans(member_id,product_code) where status in('pending','approved','paying_out');

create table bl_remittances(
  id uuid primary key default gen_random_uuid(), group_id uuid not null references bl_groups, meeting_date date not null,
  total_savings numeric(12,2) not null, total_repayments numeric(12,2) not null, grand_total numeric(12,2) not null,
  amount_matched boolean not null, actual_amount numeric(12,2), reference text,
  status text not null default 'pending' check(status in('pending','confirmed','deleted')),
  logged_by uuid references bl_staff, confirmed_by uuid references bl_staff, confirmed_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table bl_expenses(
  id uuid primary key default gen_random_uuid(), branch_id uuid references bl_branches, spent_on date not null, category text not null, description text,
  amount numeric(12,2) not null check(amount>0), recorded_by uuid references bl_staff, deleted boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table bl_paybill(   -- customer payments received on the Paybill
  id uuid primary key default gen_random_uuid(), trans_id text not null unique, amount numeric(12,2) not null check(amount>0),
  account_ref text, phone text, payer_name text, paid_at timestamptz not null, status text not null default 'unmatched'
    check(status in('unmatched','matched')), member_id uuid references bl_members, group_id uuid references bl_groups,
  matched_to text, matched_by uuid references bl_staff,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table bl_payouts(   -- M-Pesa loan disbursements
  id uuid primary key default gen_random_uuid(), loan_id uuid not null references bl_loans, amount numeric(12,2) not null check(amount>0),
  phone text not null, fee_method text not null, status text not null default 'queued' check(status in('queued','sent','paid','failed','unknown')),
  conversation_id text, receipt text, detail text, requested_by uuid references bl_staff,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create unique index on bl_payouts(loan_id) where status in('queued','sent','paid','unknown');  -- a loan can never be paid twice

create table bl_audit(
  id bigint generated always as identity primary key, staff_id uuid, staff_name text, action text not null,
  branch_id uuid references bl_branches, entity text, entity_id text, detail jsonb, created_at timestamptz not null default now());

create table bl_pulse(id int primary key default 1 check(id=1), at timestamptz not null default now());
insert into bl_pulse default values;
-- Unlocks the encrypted copy kept on a staff member's own device. Only that active staff member can fetch it.
create table bl_device_keys(staff_id uuid primary key references bl_staff on delete cascade,
  key text not null default replace(gen_random_uuid()::text||gen_random_uuid()::text,'-',''));

create index on bl_groups(officer_id); create index on bl_groups(branch_id); create index on bl_audit(branch_id,id); create index on bl_members(group_id);
create index on bl_loans(member_id); create index on bl_loans(group_id);
create index on bl_repayments(paid_on); create index on bl_repayments(loan_id); create index on bl_repayments(member_id); create index on bl_repayments(group_id);
create index on bl_savings(saved_on); create index on bl_savings(member_id); create index on bl_savings(group_id); create index on bl_savings(repayment_id);
create index on bl_repayments(id) where status='pending'; create index on bl_savings(id) where status='pending';
create index on bl_fees(paid_on); create index on bl_fees(group_id); create index on bl_remittances(group_id); create index on bl_meetings(group_id);

create function bl__touch() returns trigger language plpgsql set search_path=public as $$ begin new.updated_at:=now(); return new; end $$;
do $$ declare t text; begin
  foreach t in array array['branches','staff','settings','products','groups','members','loans','meetings','repayments','savings','fees','remittances','expenses','paybill','payouts'] loop
    execute format('create trigger touch before update on bl_%s for each row execute function bl__touch()',t);
    execute format('create index on bl_%s(updated_at)',t);
  end loop;
end $$;

-- ───────────────────────── identity and access ─────────────────────────
create function bl_today() returns date language sql stable set search_path=public as $$ select (now() at time zone 'Africa/Nairobi')::date $$;
create function bl_me() returns uuid language sql stable security definer set search_path=public as
$$ select id from bl_staff where auth_user_id=auth.uid() and status='active' $$;
create function bl_can(p_action text) returns boolean language sql stable security definer set search_path=public as $$
  select coalesce((select case when role in('admin','ceo') then true
    -- Approving is a job given to named people. A branch manager runs the branch but approves only what was assigned to them.
    when role='branch_manager' and p_action='correct' then coalesce((perms->>'approve_collections')::boolean,false)
    when role='branch_manager' and p_action not in('approve_members','approve_collections','approve_loans','disburse') then p_action<>'admin'
    when p_action in('approve_members','record_savings','record_repayments','submit_loans','approve_collections','approve_loans','disburse','view_reports','manage_paybill')
      then coalesce((perms->>p_action)::boolean,false)
    else false end from bl_staff where auth_user_id=auth.uid() and status='active'),false) $$;
create function bl_sees_all() returns boolean language sql stable security definer set search_path=public as
$$ select exists(select 1 from bl_staff where auth_user_id=auth.uid() and status='active' and (role in('admin','ceo') or (role='branch_manager' and branch_id is null))) $$;
create function bl_my_branch() returns uuid language sql stable security definer set search_path=public as
$$ select branch_id from bl_staff where auth_user_id=auth.uid() and status='active' $$;
create function bl_scope_groups() returns setof uuid language sql stable security definer set search_path=public as $$
  select g.id from bl_groups g join bl_staff me on me.auth_user_id=auth.uid() and me.status='active'
  where me.role in('admin','ceo') or (me.role='branch_manager' and (me.branch_id is null or g.branch_id=me.branch_id)) or g.officer_id=me.id or g.created_by=me.id and g.officer_id is null
     or (me.role='supervisor' and g.branch_id=me.branch_id) $$;

do $$ declare t text; begin
  foreach t in array array['branches','staff','settings','products','groups','members','loans','meetings','repayments','savings','fees','remittances','expenses','paybill','payouts','audit'] loop
    execute format('alter table bl_%s enable row level security',t);
    execute format('revoke all on bl_%s from anon, authenticated',t);
    execute format('grant select on bl_%s to authenticated',t);
  end loop;
  foreach t in array array['branches','staff','settings','products'] loop
    execute format('create policy r on bl_%s for select to authenticated using ((select bl_me()) is not null)',t); end loop;
  foreach t in array array['members','loans','meetings','repayments','savings','fees','remittances'] loop
    execute format('create policy r on bl_%s for select to authenticated using ((select bl_sees_all()) or group_id in(select bl_scope_groups()))',t); end loop;
end $$;
alter table bl_pulse enable row level security; alter table bl_device_keys enable row level security;
revoke all on bl_pulse,bl_device_keys from anon,authenticated; grant select on bl_pulse to authenticated;
create policy r on bl_pulse for select to authenticated using((select bl_me()) is not null);
create policy r on bl_groups for select to authenticated using((select bl_sees_all()) or id in(select bl_scope_groups()));
create policy r on bl_expenses for select to authenticated using((select bl_sees_all()) or ((select bl_can('manage')) and branch_id=(select bl_my_branch())));
create policy r on bl_paybill for select to authenticated using((select bl_sees_all()) or (status='unmatched' and (select bl_can('manage_paybill'))) or group_id in(select bl_scope_groups()));
create policy r on bl_payouts for select to authenticated using((select bl_can('disburse')) and loan_id in(select id from bl_loans));
create policy r on bl_audit for select to authenticated using((select bl_sees_all()));

-- ───────────────────────── internal helpers ─────────────────────────
create function bl__need(p_action text) returns uuid language plpgsql stable security definer set search_path=public as $$
declare m uuid:=bl_me(); begin
  if m is null then raise exception 'Your account is not active in this system.'; end if;
  if p_action is not null and not bl_can(p_action) then raise exception 'You do not have permission to do this.'; end if;
  return m; end $$;
create function bl__need_group(p_group uuid) returns void language plpgsql stable security definer set search_path=public as $$ begin
  if p_group is null or not exists(select 1 from bl_scope_groups() x where x=p_group) then raise exception 'That group is not in your portfolio.'; end if; end $$;
-- Which branch a record belongs to, so the Audit Log follows the branch filter too.
create function bl__entity_branch(p_entity text,p_id text,p_detail jsonb) returns uuid language plpgsql stable security definer set search_path=public as $$
declare k text:=coalesce(p_id,p_detail->'ids'->>0); g uuid; begin
  if k is null then return null; end if;
  if p_entity='loan' then select group_id into g from bl_loans where code=k or id::text=k;
  elsif p_entity='paybill' then select group_id into g from bl_paybill where id::text=k or trans_id=k;
  elsif k !~ '^[0-9a-f]{8}-[0-9a-f-]{27}$' then return null;
  elsif p_entity='branch' then return k::uuid;
  elsif p_entity='staff' then return (select branch_id from bl_staff where id=k::uuid);
  elsif p_entity='expense' then return (select branch_id from bl_expenses where id=k::uuid);
  elsif p_entity='group' then g:=k::uuid;
  elsif p_entity='member' then select group_id into g from bl_members where id=k::uuid;
  elsif p_entity in('saving','savings') then select group_id into g from bl_savings where id=k::uuid;
  elsif p_entity='repayment' then select group_id into g from bl_repayments where id=k::uuid;
  elsif p_entity='remittance' then select group_id into g from bl_remittances where id=k::uuid;
  elsif p_entity='meeting' then select group_id into g from bl_meetings where id=k::uuid;
  elsif p_entity='payout' then select l.group_id into g from bl_payouts o join bl_loans l on l.id=o.loan_id where o.id=k::uuid; end if;
  return (select branch_id from bl_groups where id=g); end $$;
create function bl__log(p_action text,p_entity text,p_id text,p_detail jsonb default null) returns void language sql security definer set search_path=public as $$
  insert into bl_audit(staff_id,staff_name,action,branch_id,entity,entity_id,detail)
  select s.id,coalesce(s.full_name,'M-Pesa'),p_action,bl__entity_branch(p_entity,p_id,p_detail),p_entity,p_id,p_detail from (select 1) x left join bl_staff s on s.id=bl_me();
  update bl_pulse set at=now() $$;
create function bl__date(p text) returns date language plpgsql stable set search_path=public as $$
declare d date:=coalesce(nullif(p,'')::date,bl_today()); begin
  if d>bl_today() then raise exception 'The date cannot be in the future.'; end if; return d; end $$;
create function bl__money(p text) returns numeric language plpgsql immutable set search_path=public as $$
declare a numeric; begin
  a:=nullif(p,'')::numeric;
  if a is null or a<=0 or a<>round(a,2) or a>100000000 then raise exception 'Enter a valid amount.'; end if; return a; end $$;
create function bl_phone(p text) returns text language plpgsql immutable set search_path=public as $$
declare s text:=regexp_replace(coalesce(p,''),'\D','','g'); begin
  if s ~ '^254[17]\d{8}$' then return '0'||substr(s,4); elsif s ~ '^[17]\d{8}$' then return '0'||s;
  elsif s ~ '^0[17]\d{8}$' then return s; end if; return null; end $$;

create function bl_quote(p_code text,p_amount numeric,p_months int,p_freq text) returns jsonb language plpgsql stable security definer set search_path=public as $$
declare x bl_products; i numeric; n int; t numeric; begin
  select * into x from bl_products where code=p_code and active;
  if not found then raise exception 'Select a loan product.'; end if;
  if x.monthly_rate is null then raise exception 'The interest rate for % has not been set. An administrator must enter it in Settings first.',x.name; end if;
  if p_amount is null or p_amount<>trunc(p_amount) then raise exception 'Enter the loan amount in whole shillings.'; end if;
  if p_amount<x.min_amount then raise exception 'The minimum for % is KES %.',x.name,to_char(x.min_amount,'FM999,999,999'); end if;
  if p_amount>x.max_amount then raise exception 'The maximum for % is KES %.',x.name,to_char(x.max_amount,'FM999,999,999'); end if;
  if p_months is null or p_months<x.min_months or p_months>coalesce(x.max_months,60) then
    raise exception '% runs from % to % month(s).',x.name,x.min_months,coalesce(x.max_months,60); end if;
  if p_freq is null or p_freq not in('monthly','weekly') then raise exception 'Select monthly or weekly repayments.'; end if;
  i:=round(p_amount*x.monthly_rate/100*p_months); n:=p_months*case p_freq when 'weekly' then 4 else 1 end; t:=p_amount+i;
  return jsonb_build_object('interest',i,'periods',n,'total',t,'installment',ceil(t/n),
    'fee',case when x.fee_pct_from is not null and p_amount>=x.fee_pct_from then round(p_amount*x.fee_pct/100) else x.fee_flat end,
    'rate',x.monthly_rate,'name',x.name); end $$;
-- Stops accidental double entry. The screen shows the message and lets the person confirm it is a genuine second entry.
create function bl__dup(p_ok boolean,p_member uuid,p_loan uuid,p_amount numeric,p_date date,p_ref text,p_skip uuid default null) returns void language plpgsql stable security definer set search_path=public as $$
declare hit boolean; begin
  if coalesce(p_ok,false) then return; end if;
  if p_loan is null then hit:=exists(select 1 from bl_savings where member_id=p_member and kind='deposit' and amount=p_amount and saved_on=p_date and status in('pending','approved') and id is distinct from p_skip);
  else hit:=exists(select 1 from bl_repayments where loan_id=p_loan and amount=p_amount and paid_on=p_date and status in('pending','approved') and id is distinct from p_skip); end if;
  if hit then raise exception using errcode='BL001',message='This member already has a '||case when p_loan is null then 'saving' else 'repayment' end||' of KES '||to_char(p_amount,'FM999,999,990.00')||' on '||to_char(p_date,'DD Mon YYYY')||'.'; end if;
  if coalesce(trim(p_ref),'')<>'' and exists(select 1 from bl_savings where upper(reference)=upper(trim(p_ref)) and kind='deposit' and status in('pending','approved') and id is distinct from p_skip
     union all select 1 from bl_repayments where upper(reference)=upper(trim(p_ref)) and status in('pending','approved') and id is distinct from p_skip) then
    raise exception using errcode='BL001',message='Transaction code '||upper(trim(p_ref))||' is already used on another entry.'; end if; end $$;
create function bl__live_member(p_member uuid) returns void language plpgsql stable security definer set search_path=public as $$ begin
  if exists(select 1 from bl_members where id=p_member and status in('exited','deleted')) then raise exception 'This member has left. Reactivate them before changing their records.'; end if; end $$;
create function bl__reason(p jsonb) returns void language plpgsql immutable set search_path=public as $$ begin
  if coalesce(trim(p->>'reason'),'')='' then raise exception 'Give a reason.'; end if; end $$;
create function bl__branch(p text) returns uuid language plpgsql stable security definer set search_path=public as $$
declare b uuid:=coalesce(bl_my_branch(),nullif(p,'')::uuid); begin   -- people tied to one branch always work in it
  if bl_can('admin') then b:=coalesce(nullif(p,'')::uuid,b); end if;
  if b is null and (select count(*) from bl_branches where status='active')=1 then select id into b from bl_branches where status='active'; end if;
  if b is null then raise exception 'Select a branch.'; end if;
  if not exists(select 1 from bl_branches where id=b and status='active') then raise exception 'That branch is closed.'; end if; return b; end $$;
create function bl__due(p_start date,p_freq text,k int) returns date language sql immutable set search_path=public as
$$ select case p_freq when 'weekly' then p_start+7*k else (p_start+make_interval(months=>k))::date end $$;

create function bl__credit(p_member uuid,p_amount numeric) returns void language plpgsql security definer set search_path=public as $$
declare b numeric; begin
  select savings_balance into b from bl_members where id=p_member for update;
  if b+p_amount<0 then raise exception 'The member has only KES % in savings.',to_char(b,'FM999,999,990.00'); end if;
  update bl_members set savings_balance=b+p_amount where id=p_member; end $$;

-- Keeps the balance shown beside every payment right after an edit or delete.
create function bl__rebalance(p_loan uuid) returns void language sql security definer set search_path=public as $$
  update bl_repayments r set balance_after=x.b from (select q.id,l.total_payable-sum(q.applied) over(order by q.paid_on,q.created_at,q.id) b
    from bl_repayments q join bl_loans l on l.id=q.loan_id where q.loan_id=p_loan and q.status='approved') x where r.id=x.id and r.balance_after is distinct from x.b $$;
-- Applies an approved payment. Anything above the loan balance goes to the member's savings.
create function bl__apply(p_id uuid,p_by uuid) returns void language plpgsql security definer set search_path=public as $$
declare r bl_repayments; l bl_loans; a numeric; i numeric; begin
  select * into r from bl_repayments where id=p_id for update;
  if r.status<>'pending' then raise exception 'This repayment was already reviewed.'; end if;
  select * into l from bl_loans where id=r.loan_id for update;
  a:=case when l.status in('active','defaulted') then least(r.amount,l.total_payable-l.paid) else 0 end;
  i:=case when a=l.total_payable-l.paid then l.interest-l.paid_interest else least(round(a*l.interest/l.total_payable,2),l.interest-l.paid_interest) end;
  if l.status not in('active','defaulted') then i:=0; end if;
  update bl_repayments set status='approved',applied=a,interest=i,principal=a-i,excess=amount-a,
    reviewed_by=p_by,reviewed_at=now() where id=p_id;
  if a>0 then update bl_loans set paid=paid+a,paid_interest=paid_interest+i,
    status=case when paid+a>=total_payable then 'completed' else status end,
    closed_on=case when paid+a>=total_payable then r.paid_on end where id=l.id; end if;
  if r.amount>a then
    insert into bl_savings(op_id,member_id,group_id,kind,amount,saved_on,method,reference,repayment_id,status,recorded_by,reviewed_by,reviewed_at)
      values(gen_random_uuid(),r.member_id,r.group_id,'excess',r.amount-a,r.paid_on,r.method,r.reference,r.id,'approved',r.recorded_by,p_by,now());
    perform bl__credit(r.member_id,r.amount-a); end if;
  perform bl__rebalance(r.loan_id); end $$;
-- Takes an approved repayment back off the loan, including anything it moved to or from savings.
create function bl__undo(p_id uuid,p_reason text) returns void language plpgsql security definer set search_path=public as $$
declare r bl_repayments; x bl_savings; begin
  select * into r from bl_repayments where id=p_id for update; perform bl__live_member(r.member_id); perform 1 from bl_loans where id=r.loan_id for update;
  if r.applied>0 then update bl_loans set paid=paid-r.applied,paid_interest=paid_interest-r.interest,
    status=case when status='completed' then 'active' else status end,closed_on=null where id=r.loan_id; end if;
  for x in select * from bl_savings where repayment_id=r.id and status='approved' loop
    perform bl__credit(x.member_id,-x.amount); update bl_savings set status='voided',reason=p_reason where id=x.id; end loop;
  update bl_repayments set status='voided',reason=p_reason,applied=0,principal=0,interest=0,excess=0,balance_after=null where id=r.id;
  perform bl__rebalance(r.loan_id); end $$;
create function bl__offset(p_member uuid,p_loan uuid,p_amount numeric,p_date date,p_op uuid,p_by uuid) returns void language plpgsql security definer set search_path=public as $$
declare l bl_loans; r uuid; begin
  select * into l from bl_loans where id=p_loan for update;
  if l.member_id is distinct from p_member or l.status not in('active','defaulted') then raise exception 'That loan is not open for this member.'; end if;
  if p_amount>l.total_payable-l.paid then raise exception 'The loan balance is only KES %.',to_char(l.total_payable-l.paid,'FM999,999,990.00'); end if;
  perform bl__credit(p_member,-p_amount);
  insert into bl_repayments(op_id,loan_id,member_id,group_id,amount,paid_on,method,recorded_by) values(p_op,l.id,p_member,l.group_id,p_amount,p_date,'From savings',p_by) returning id into r;
  perform bl__apply(r,p_by);
  insert into bl_savings(op_id,member_id,group_id,kind,amount,saved_on,method,reference,repayment_id,status,recorded_by,reviewed_by,reviewed_at)
    values(gen_random_uuid(),p_member,l.group_id,'offset',-p_amount,p_date,'To loan',l.code,r,'approved',p_by,p_by,now()); end $$;

create function bl__activate(p_loan uuid,p_fee_method text,p_method text,p_ref text,p_date date,p_by uuid) returns void language plpgsql security definer set search_path=public as $$
declare l bl_loans; begin
  select * into l from bl_loans where id=p_loan for update;
  update bl_loans set status='active',fee_method=p_fee_method,disburse_method=p_method,disburse_reference=p_ref,start_date=p_date,
    end_date=bl__due(p_date,l.frequency,l.periods),disbursed_by=p_by,
    amount_disbursed=l.principal-case p_fee_method when 'deducted' then l.processing_fee else 0 end where id=p_loan;
  if l.processing_fee>0 then insert into bl_fees(member_id,loan_id,group_id,kind,amount,paid_on,method,reference,recorded_by)
    values(l.member_id,l.id,l.group_id,'processing',l.processing_fee,p_date,case p_fee_method when 'deducted' then 'Deducted from loan' else p_method end,p_ref,p_by); end if; end $$;

-- ───────────────────────── actions (called only through bl_do) ─────────────────────────
create function bl_a_group(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); boss boolean:=bl_can('manage'); g uuid:=nullif(p->>'id','')::uuid; off uuid:=nullif(p->>'officer_id','')::uuid; st text; b uuid; cur bl_groups; c text; begin
  if coalesce(trim(p->>'name'),'')='' then raise exception 'Group name is required.'; end if;
  if coalesce(p->>'group_number','')<>'' and p->>'group_number'!~'^[1-9][0-9]{0,6}$' then raise exception 'The group number must be a whole number.'; end if;
  if g is not null then select * into cur from bl_groups where id=g for update; perform bl__need_group(g); if cur.status='deleted' then raise exception 'This group was deleted.'; end if; end if;
  b:=case when g is null or (boss and coalesce(p->>'branch_id','')<>'') then bl__branch(p->>'branch_id') else cur.branch_id end;
  if coalesce(p->>'group_number','')='' then p:=p||jsonb_build_object('group_number',coalesce(cur.group_number,(select coalesce(max(group_number),0)+1 from bl_groups where branch_id=b and status<>'deleted'))); end if;
  if g is null and not boss then off:=me; end if;
  if g is not null and not boss then off:=cur.officer_id; end if;
  if off is not null and (g is null or off is distinct from cur.officer_id or b<>cur.branch_id) and not exists(select 1 from bl_staff where id=off and status='active' and (branch_id is null or branch_id=b)) then raise exception 'The loan officer must be active and belong to the same branch.'; end if;
  if g is null then
    st:=case when bl_can('approve_members') then coalesce(nullif(p->>'status',''),'active') else 'pending' end;
    if st not in('active','pending','inactive') then raise exception 'Unknown status.'; end if;
    insert into bl_groups(branch_id,group_number,name,meeting_day,meeting_time,meeting_location,chairman_name,chairman_phone,treasurer_name,treasurer_phone,officer_id,status,created_by)
    values(b,(p->>'group_number')::int,trim(p->>'name'),p->>'meeting_day',p->>'meeting_time',p->>'meeting_location',p->>'chairman_name',p->>'chairman_phone',p->>'treasurer_name',p->>'treasurer_phone',off,st,me) returning id into g;
  else
    st:=case when boss and (cur.status<>'pending' or bl_can('approve_members')) then coalesce(nullif(p->>'status',''),cur.status) else cur.status end; if st not in('active','pending','inactive') then raise exception 'Unknown status.'; end if;
    if st='inactive' and cur.status<>'inactive' and exists(select 1 from bl_members where group_id=g and status in('active','pending')) then raise exception 'Move or exit this group''s members first.'; end if;
    update bl_groups set branch_id=b,group_number=(p->>'group_number')::int,name=trim(p->>'name'),meeting_day=p->>'meeting_day',meeting_time=p->>'meeting_time',
      meeting_location=p->>'meeting_location',chairman_name=p->>'chairman_name',chairman_phone=p->>'chairman_phone',treasurer_name=p->>'treasurer_name',
      treasurer_phone=p->>'treasurer_phone',officer_id=off,status=st where id=g;
  end if;
  perform bl__log('save_group','group',g::text,p); return jsonb_build_object('id',g);
exception when unique_violation then get stacked diagnostics c=constraint_name;
  raise exception '%',case when c='bl_groups_name' then 'This branch already has a group with that name.' else 'That group number is already used in this branch.' end; end $$;

create function bl_a_branch(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('admin'); b uuid:=nullif(p->>'id','')::uuid; st text:=coalesce(nullif(p->>'status',''),'active'); begin
  if coalesce(trim(p->>'name'),'')='' then raise exception 'Branch name is required.'; end if;
  if b is null then insert into bl_branches(name,location,phone,email,manager_name,address,notes) values(trim(p->>'name'),p->>'location',p->>'phone',p->>'email',p->>'manager_name',p->>'address',p->>'notes') returning id into b;
  else
    if st='closed' and exists(select 1 from bl_groups where branch_id=b and status in('active','pending')) then raise exception 'Move this branch''s groups to another branch before closing it.'; end if;
    if st='closed' and exists(select 1 from bl_staff where branch_id=b and status='active') then raise exception 'Move this branch''s staff to another branch before closing it.'; end if;
    if st='closed' and not exists(select 1 from bl_branches where id<>b and status='active') then raise exception 'At least one branch must stay open.'; end if;
    update bl_branches set name=trim(p->>'name'),location=p->>'location',phone=p->>'phone',email=p->>'email',manager_name=p->>'manager_name',address=p->>'address',notes=p->>'notes',status=st where id=b; end if;
  perform bl__log('save_branch','branch',b::text,p); return jsonb_build_object('id',b);
exception when unique_violation then raise exception 'A branch with that name already exists.'; end $$;

-- Delete for records with no money behind them. Anything with history is protected and the message says what to do instead.
create function bl_a_delete(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); i uuid:=(p->>'id')::uuid; k text:=p->>'kind'; g bl_groups; m bl_members; l bl_loans; q bl_remittances; n int; begin
  if k='group' then perform bl__need('manage'); select * into g from bl_groups where id=i for update; perform bl__need_group(g.id);
    select count(*) into n from bl_members where group_id=i and status<>'deleted'; if n>0 then raise exception 'This group still has % member(s). Move them to another group first.',n; end if;
    update bl_groups set status='deleted' where id=i;
  elsif k='member' then perform bl__need('manage'); perform bl__reason(p); select * into m from bl_members where id=i for update; perform bl__need_group(m.group_id);
    if exists(select 1 from bl_savings where member_id=i and status in('pending','approved')) or exists(select 1 from bl_repayments where member_id=i and status in('pending','approved')) or exists(select 1 from bl_loans where member_id=i and status not in('deleted','rejected','cancelled'))
      then raise exception 'This member has savings or loan records. Use Member exit instead, or delete those entries first if they were mistakes.'; end if;
    if exists(select 1 from bl_fees where member_id=i and not voided and method='Paybill') then raise exception 'The registration fee came through the Paybill. Undo that match in Paybill Payments first.'; end if;
    update bl_fees set voided=true where member_id=i; update bl_members set status='deleted' where id=i;
  elsif k='loan' then select * into l from bl_loans where id=i for update; perform bl__need_group(l.group_id);
    if not (bl_can('manage') or (l.status='pending' and l.applied_by=me)) then raise exception 'You do not have permission to do this.'; end if;
    if l.status in('approved','active','completed','defaulted') then perform bl__need('approve_loans'); end if;
    if l.status in('paying_out','deleted') then raise exception 'This loan cannot be deleted now.'; end if;
    if l.start_date is not null then
      perform bl__reason(p); select count(*) into n from bl_repayments where loan_id=i and status in('pending','approved'); if n>0 then raise exception 'This loan has % repayment(s). Delete them first if the loan was a mistake.',n; end if;
      if exists(select 1 from bl_payouts where loan_id=i and status='paid') then raise exception 'M-Pesa has already sent this money, so the loan cannot be deleted.'; end if;
      update bl_fees set voided=true where loan_id=i; end if;
    update bl_loans set status='deleted',notes=coalesce(nullif(p->>'reason',''),notes) where id=i;
  elsif k='remittance' then perform bl__need('manage'); select * into q from bl_remittances where id=i for update; perform bl__need_group(q.group_id); if q.status='confirmed' then perform bl__need('correct'); end if; update bl_remittances set status='deleted' where id=i;
  elsif k='regfee' then perform bl__need('manage'); perform bl__reason(p); select * into m from bl_members where id=i for update; perform bl__need_group(m.group_id); perform bl__live_member(i);
    if exists(select 1 from bl_fees where member_id=i and kind='registration' and not voided and method='Paybill') then raise exception 'This fee came through the Paybill. Undo the match in Paybill Payments.'; end if;
    update bl_fees set voided=true where member_id=i and kind='registration'; update bl_members set reg_fee_paid=false where id=i;
  else raise exception 'Unknown record.'; end if;
  perform bl__log('delete_'||k,k,coalesce(l.code,p->>'id'),p); return '{}'; end $$;

create function bl_a_offset(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('correct'); m bl_members; begin
  select * into m from bl_members where id=(p->>'member_id')::uuid for update; perform bl__need_group(m.group_id); perform bl__live_member(m.id);
  if exists(select 1 from bl_repayments where op_id=(p->>'op_id')::uuid) then return '{}'; end if;
  perform bl__offset(m.id,(p->>'loan_id')::uuid,bl__money(p->>'amount'),bl__date(p->>'date'),(p->>'op_id')::uuid,me);
  perform bl__log('savings_to_loan','member',m.id::text,p); return '{}'; end $$;

-- A member leaves: savings clear the loans, any shortfall is collected, any remainder is refunded. All of it happens, or none of it.
create function bl_a_exit(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('correct'); m bl_members; l bl_loans; d date:=bl__date(p->>'date'); left_ numeric; debt numeric; o numeric; u numeric; r uuid; used numeric:=0; short numeric:=0; begin
  perform bl__reason(p); select * into m from bl_members where id=(p->>'member_id')::uuid for update; perform bl__need_group(m.group_id); perform bl__live_member(m.id);
  if exists(select 1 from bl_savings where member_id=m.id and status='pending') or exists(select 1 from bl_repayments where member_id=m.id and status='pending') then raise exception 'Approve or reject this member''s waiting entries first.'; end if;
  if exists(select 1 from bl_loans where member_id=m.id and status in('pending','approved','paying_out')) then raise exception 'This member has a loan application in progress. Reject or cancel it first.'; end if;
  perform 1 from bl_loans where member_id=m.id for update;
  select coalesce(sum(total_payable-paid),0) into debt from bl_loans where member_id=m.id and status in('active','defaulted');
  if m.savings_balance is distinct from (p->>'savings')::numeric or debt is distinct from (p->>'debt')::numeric then raise exception 'The figures changed while this was open. Close it and start again.'; end if;
  left_:=m.savings_balance;
  if debt>left_ and coalesce(p->>'shortfall_method','') not in('Cash','M-Pesa','Bank') then raise exception 'Savings do not cover the loans. KES % must be paid before the member can leave.',to_char(debt-left_,'FM999,999,990.00'); end if;
  if left_>debt and coalesce(p->>'refund_method','') not in('Cash','M-Pesa','Bank') then raise exception 'Say how the refund was paid.'; end if;
  if (case when debt>left_ then p->>'shortfall_method' when left_>debt then p->>'refund_method' else 'Cash' end)<>'Cash' and coalesce(trim(p->>'reference'),'')='' then raise exception 'Enter the transaction code.'; end if;
  for l in select * from bl_loans where member_id=m.id and status in('active','defaulted') order by start_date,created_at loop
    o:=l.total_payable-l.paid; u:=least(o,left_);
    if u>0 then perform bl__offset(m.id,l.id,u,d,gen_random_uuid(),me); left_:=left_-u; used:=used+u; end if;
    if o>u then insert into bl_repayments(op_id,loan_id,member_id,group_id,amount,paid_on,method,reference,recorded_by) values(gen_random_uuid(),l.id,m.id,l.group_id,o-u,d,p->>'shortfall_method',p->>'reference',me) returning id into r;
      perform bl__apply(r,me); short:=short+o-u; end if;
  end loop;
  if left_>0 then perform bl__credit(m.id,-left_);
    insert into bl_savings(op_id,member_id,group_id,kind,amount,saved_on,method,reference,reason,status,recorded_by,reviewed_by,reviewed_at)
    values(gen_random_uuid(),m.id,m.group_id,'withdrawal',-left_,d,p->>'refund_method',p->>'reference','Member exit','approved',me,me,now()); end if;
  update bl_members set status='exited',exited_on=d,exit_reason=p->>'reason' where id=m.id;
  perform bl__log('member_exit','member',m.id::text,p||jsonb_build_object('used',used,'shortfall',short,'refund',left_));
  return jsonb_build_object('used',used,'shortfall',short,'refund',left_); end $$;

create function bl_a_review(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('approve_members'); st text:=case when (p->>'approve')::boolean then 'active' else 'inactive' end; n int; begin
  if p->>'kind'='group' then perform bl__need_group((p->>'id')::uuid); update bl_groups set status=st where id=(p->>'id')::uuid and status='pending';
  elsif p->>'kind'='member' then perform bl__need_group((select group_id from bl_members where id=(p->>'id')::uuid)); update bl_members set status=st where id=(p->>'id')::uuid and status='pending';
  else raise exception 'Unknown record.'; end if;
  get diagnostics n=row_count; if n=0 then raise exception 'This was already reviewed.'; end if;
  perform bl__log(case st when 'active' then 'approve_' else 'reject_' end||(p->>'kind'),p->>'kind',p->>'id',p); return '{}'; end $$;

create function bl_a_member(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); m uuid:=nullif(p->>'id','')::uuid; g uuid:=nullif(p->>'group_id','')::uuid; ph text:=bl_phone(p->>'phone');
  fee numeric; cur bl_members; nid text:=upper(regexp_replace(coalesce(p->>'national_id',''),'\s','','g')); k jsonb:=coalesce(p->'next_of_kin','[]'); c text; begin
  perform bl__need_group(g);
  if coalesce(trim(p->>'full_name'),'')='' or coalesce(trim(p->>'national_id'),'')='' then raise exception 'Full name and national ID are required.'; end if;
  if ph is null then raise exception 'Enter a valid Kenyan phone number.'; end if;
  if exists(select 1 from bl_members where national_id=nid and status<>'deleted' and id is distinct from m) then
    raise exception 'That national ID already belongs to %.',(select x.full_name||case x.status when 'exited' then ', who left. Reactivate them instead' else '' end from bl_members x where x.national_id=nid and x.status<>'deleted' limit 1); end if;
  if not coalesce((p->>'confirm')::boolean,false) and exists(select 1 from bl_members where phone=ph and status not in('deleted','exited') and id is distinct from m) then
    raise exception using errcode='BL001',message='Phone '||ph||' is already used by '||(select full_name from bl_members where phone=ph and status not in('deleted','exited') and id is distinct from m limit 1)||'.'; end if;
  if m is null then
    if jsonb_array_length(k)=0 or coalesce(trim(k->0->>'full_name'),'')='' or coalesce(trim(k->0->>'phone'),'')='' then raise exception 'At least one next of kin with a name and phone is required.'; end if;
    if not exists(select 1 from bl_groups where id=g and status='active') then raise exception 'The group must be active.'; end if;
    select registration_fee into fee from bl_settings;
    insert into bl_members(full_name,national_id,phone,date_of_birth,gender,email,address,nearest_town,occupation,employer,income_estimate,group_id,next_of_kin,registration_fee,registered_on,status,created_by)
    values(trim(p->>'full_name'),nid,ph,nullif(p->>'date_of_birth','')::date,p->>'gender',p->>'email',p->>'address',p->>'nearest_town',p->>'occupation',p->>'employer',
      nullif(p->>'income_estimate','')::numeric,g,k,fee,bl__date(p->>'registered_on'),case when bl_can('approve_members') then 'active' else 'pending' end,me) returning id into m;
    if coalesce(p->>'fee_method','')<>'' then perform bl_a_regfee(jsonb_build_object('member_id',m,'method',p->>'fee_method','reference',p->>'fee_reference','date',p->>'registered_on')); end if;
  else
    select * into cur from bl_members where id=m for update; perform bl__need_group(cur.group_id); perform bl__live_member(m);
    if cur.group_id<>g and not bl_can('manage') then raise exception 'Only a manager can move a member to another group.'; end if;
    update bl_members set full_name=trim(p->>'full_name'),national_id=nid,phone=ph,date_of_birth=nullif(p->>'date_of_birth','')::date,gender=p->>'gender',
      email=p->>'email',address=p->>'address',nearest_town=p->>'nearest_town',occupation=p->>'occupation',employer=p->>'employer',
      income_estimate=nullif(p->>'income_estimate','')::numeric,group_id=g,next_of_kin=case when jsonb_array_length(k)>0 then k else next_of_kin end where id=m;
    if cur.group_id<>g then update bl_savings set group_id=g where member_id=m and status='pending'; update bl_repayments set group_id=g where member_id=m and status='pending';
      update bl_loans set group_id=g where member_id=m;  -- open and past loans follow the member's officer
    end if;
  end if;
  perform bl__log('save_member','member',m::text,jsonb_build_object('name',p->>'full_name','group_id',g)); return jsonb_build_object('id',m);
exception when unique_violation then get stacked diagnostics c=constraint_name;
  if c like 'bl_members_national_id%' then raise exception 'That national ID already belongs to %.',(select x.full_name||case x.status when 'exited' then ', who left. Reactivate them instead' else '' end from bl_members x where x.national_id=nid and x.status<>'deleted' limit 1); end if; raise; end $$;

create function bl_a_regfee(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); m bl_members; begin
  select * into m from bl_members where id=(p->>'member_id')::uuid for update; perform bl__need_group(m.group_id);
  if m.reg_fee_paid then raise exception 'The registration fee is already recorded.'; end if;
  insert into bl_fees(member_id,group_id,kind,amount,paid_on,method,reference,recorded_by) values(m.id,m.group_id,'registration',m.registration_fee,bl__date(p->>'date'),coalesce(nullif(p->>'method',''),'Cash'),p->>'reference',me);
  update bl_members set reg_fee_paid=true where id=m.id;
  perform bl__log('registration_fee','member',m.id::text,jsonb_build_object('amount',m.registration_fee)); return '{}'; end $$;

create function bl_a_member_status(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('manage'); m bl_members; st text:=p->>'status'; begin
  if st not in('active','inactive') then raise exception 'Unknown status.'; end if;
  select * into m from bl_members where id=(p->>'id')::uuid for update; perform bl__need_group(m.group_id);
  if m.status='pending' then perform bl__need('approve_members'); end if;
  if m.status='deleted' then raise exception 'This member was deleted.'; end if;
  if st='active' and not exists(select 1 from bl_groups where id=m.group_id and status='active') then raise exception 'The member''s group is not active.'; end if;
  if st='inactive' then
    if exists(select 1 from bl_loans where member_id=m.id and status in('pending','approved','paying_out','active','defaulted')) then raise exception 'This member still has an open loan.'; end if;
    if m.savings_balance>0 then raise exception 'Refund the member''s savings first.'; end if;
  end if;
  update bl_members set status=st,exited_on=null,exit_reason=null where id=m.id; perform bl__log('member_'||st,'member',m.id::text); return '{}'; end $$;

create function bl_a_meeting(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); g uuid:=(p->>'group_id')::uuid; d date:=bl__date(p->>'date'); x jsonb; old jsonb; ns int:=0; nr int:=0; m uuid; l bl_loans; begin
  perform bl__need_group(g); perform pg_advisory_xact_lock(hashtextextended(p->>'op_id',0));
  select result into old from bl_meetings where id=(p->>'op_id')::uuid; if found then return old; end if;   -- safe retry
  if not coalesce((p->>'confirm')::boolean,false) then
    if exists(select 1 from bl_meetings where group_id=g and meeting_date=d) then raise exception using errcode='BL001',message='A meeting for this group on '||to_char(d,'DD Mon YYYY')||' is already recorded.'; end if;
    select count(*) into ns from (select 1 from jsonb_array_elements(coalesce(p->'savings','[]')) v join bl_savings q on q.member_id=(v->>'member_id')::uuid and q.amount=(v->>'amount')::numeric and q.saved_on=d and q.kind='deposit' and q.status in('pending','approved')
      union all select 1 from jsonb_array_elements(coalesce(p->'repayments','[]')) v join bl_repayments q on q.loan_id=(v->>'loan_id')::uuid and q.amount=(v->>'amount')::numeric and q.paid_on=d and q.status in('pending','approved')) z;
    if ns>0 then raise exception using errcode='BL001',message=ns||' of these amounts are already recorded for the same members on this date.'; end if; end if;
  insert into bl_meetings(id,group_id,meeting_date,absent,recorded_by) values((p->>'op_id')::uuid,g,d,
    array(select jsonb_array_elements_text(coalesce(p->'absent','[]'))::uuid),me);
  for x in select * from jsonb_array_elements(coalesce(p->'savings','[]')) loop
    perform bl__need('record_savings');
    select id into m from bl_members where id=(x->>'member_id')::uuid and group_id=g and status='active'; if m is null then raise exception 'A member is no longer active in this group.'; end if;
    insert into bl_savings(op_id,member_id,group_id,kind,amount,saved_on,method,recorded_by) values((x->>'op_id')::uuid,m,g,'deposit',bl__money(x->>'amount'),d,'Meeting',me); ns:=ns+1;
  end loop;
  for x in select * from jsonb_array_elements(coalesce(p->'repayments','[]')) loop
    perform bl__need('record_repayments');
    select * into l from bl_loans where id=(x->>'loan_id')::uuid and group_id=g and status in('active','defaulted'); if not found then raise exception 'One of the loans is no longer active. Reload and try again.'; end if;
    insert into bl_repayments(op_id,loan_id,member_id,group_id,amount,paid_on,method,recorded_by) values((x->>'op_id')::uuid,l.id,l.member_id,g,bl__money(x->>'amount'),d,'Meeting',me); nr:=nr+1;
  end loop;
  if ns+nr=0 then raise exception 'Enter at least one saving or repayment.'; end if;
  x:=jsonb_build_object('savings',ns,'repayments',nr); update bl_meetings set result=x where id=(p->>'op_id')::uuid;
  perform bl__log('meeting_submit','meeting',p->>'op_id',x); return x; end $$;

create function bl_a_saving(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('record_savings'); m bl_members; begin
  select * into m from bl_members where id=(p->>'member_id')::uuid; perform bl__need_group(m.group_id);
  if m.status<>'active' then raise exception 'The member is not active.'; end if;
  if exists(select 1 from bl_savings where op_id=(p->>'op_id')::uuid) then return '{}'; end if;
  perform bl__dup((p->>'confirm')::boolean,m.id,null,bl__money(p->>'amount'),bl__date(p->>'date'),p->>'reference');
  insert into bl_savings(op_id,member_id,group_id,kind,amount,saved_on,method,reference,recorded_by)
  values((p->>'op_id')::uuid,m.id,m.group_id,'deposit',bl__money(p->>'amount'),bl__date(p->>'date'),coalesce(nullif(p->>'method',''),'Cash'),p->>'reference',me) on conflict(op_id) do nothing;
  perform bl__log('record_saving','member',m.id::text,p); return '{}'; end $$;

create function bl_a_withdraw(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('correct'); m bl_members; a numeric:=bl__money(p->>'amount'); begin
  select * into m from bl_members where id=(p->>'member_id')::uuid for update;
  perform bl__need_group(m.group_id); perform bl__live_member(m.id);
  if exists(select 1 from bl_savings where op_id=(p->>'op_id')::uuid) then return '{}'; end if;
  perform bl__credit(m.id,-a);
  insert into bl_savings(op_id,member_id,group_id,kind,amount,saved_on,method,reference,reason,status,recorded_by,reviewed_by,reviewed_at)
  values((p->>'op_id')::uuid,m.id,m.group_id,'withdrawal',-a,bl__date(p->>'date'),coalesce(nullif(p->>'method',''),'Cash'),p->>'reference',p->>'reason','approved',me,me,now());
  perform bl__log('refund_savings','member',m.id::text,p); return '{}'; end $$;

create function bl_a_repay(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('record_repayments'); l bl_loans; begin
  select * into l from bl_loans where id=(p->>'loan_id')::uuid; perform bl__need_group(l.group_id);
  if l.status not in('active','defaulted') then raise exception 'This loan is not active.'; end if;
  if exists(select 1 from bl_repayments where op_id=(p->>'op_id')::uuid) then return '{}'; end if;
  perform bl__dup((p->>'confirm')::boolean,l.member_id,l.id,bl__money(p->>'amount'),bl__date(p->>'date'),p->>'reference');
  insert into bl_repayments(op_id,loan_id,member_id,group_id,amount,paid_on,method,reference,recorded_by)
  values((p->>'op_id')::uuid,l.id,l.member_id,l.group_id,bl__money(p->>'amount'),bl__date(p->>'date'),coalesce(nullif(p->>'method',''),'Cash'),p->>'reference',me) on conflict(op_id) do nothing;
  perform bl__log('record_repayment','loan',l.code,p); return '{}'; end $$;

create function bl_a_review_money(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('approve_collections'); ok boolean:=(p->>'approve')::boolean; i uuid; s bl_savings; r bl_repayments; n int:=0; begin
  if not ok and coalesce(trim(p->>'reason'),'')='' then raise exception 'Give a reason for the rejection.'; end if;
  for i in select x::uuid from jsonb_array_elements_text(p->'ids') x order by 1 loop
    if p->>'kind'='savings' then
      select * into s from bl_savings where id=i for update; perform bl__need_group(s.group_id); continue when s.status<>'pending';
      update bl_savings set status=case when ok then 'approved' else 'rejected' end,reason=p->>'reason',reviewed_by=me,reviewed_at=now() where id=i;
      if ok then perform bl__credit(s.member_id,s.amount); end if;
    else
      select * into r from bl_repayments where id=i for update; perform bl__need_group(r.group_id); continue when r.status<>'pending';
      if ok then perform bl__apply(i,me); else update bl_repayments set status='rejected',reason=p->>'reason',reviewed_by=me,reviewed_at=now() where id=i; end if;
    end if; n:=n+1;
  end loop;
  perform bl__log(case when ok then 'approve_' else 'reject_' end||(p->>'kind'),p->>'kind',null,jsonb_build_object('count',n,'ids',p->'ids','reason',p->>'reason'));
  return jsonb_build_object('count',n); end $$;

create function bl_a_void(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); r bl_repayments; q bl_savings; begin   -- waiting entries: the recorder may delete; approved ones: a manager, with a reason
  if p->>'kind'='repayment' then
    select * into r from bl_repayments where id=(p->>'id')::uuid for update; perform bl__need_group(r.group_id);
    if r.status='pending' and (r.recorded_by=me or bl_can('approve_collections')) then update bl_repayments set status='voided',reason=p->>'reason' where id=r.id;
    elsif r.status='approved' then perform bl__need('correct'); perform bl__reason(p);
      if r.method='Paybill' then raise exception 'This came through the Paybill. Undo the match in Paybill Payments.'; end if; perform bl__undo(r.id,p->>'reason');
    elsif r.status='pending' then raise exception 'You do not have permission to do this.'; else raise exception 'This entry was already removed.'; end if;
  else
    select * into q from bl_savings where id=(p->>'id')::uuid for update; perform bl__need_group(q.group_id);
    if q.status='pending' and (q.recorded_by=me or bl_can('approve_collections')) then update bl_savings set status='voided',reason=p->>'reason' where id=q.id;
    elsif q.status='approved' then perform bl__need('correct'); perform bl__reason(p); perform bl__live_member(q.member_id);
      if q.method='Paybill' then raise exception 'This came through the Paybill. Undo the match in Paybill Payments.'; end if;
      if q.repayment_id is not null then raise exception 'This entry belongs to a loan repayment. Delete that repayment and this is corrected too.'; end if;
      perform bl__credit(q.member_id,-q.amount); update bl_savings set status='voided',reason=p->>'reason' where id=q.id;
    elsif q.status='pending' then raise exception 'You do not have permission to do this.'; else raise exception 'This entry was already removed.'; end if;
  end if;
  perform bl__log('delete_'||(p->>'kind'),p->>'kind',p->>'id',p||jsonb_build_object('amount',coalesce(r.amount,q.amount))); return '{}'; end $$;

-- Correct an amount, date, method or code. An approved entry is taken off and put back in one step, so balances stay right.
create function bl_a_edit_money(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); r bl_repayments; q bl_savings; a numeric:=bl__money(p->>'amount'); d date:=bl__date(p->>'date'); mt text:=coalesce(nullif(p->>'method',''),'Cash'); ok boolean:=(p->>'confirm')::boolean; begin
  if p->>'kind'='repayment' then
    select * into r from bl_repayments where id=(p->>'id')::uuid for update; perform bl__need_group(r.group_id); perform bl__live_member(r.member_id);
    if r.method in('Paybill','From savings') then raise exception 'This entry cannot be edited. Delete or undo it, then record it again.'; end if;
    perform bl__dup(ok,r.member_id,r.loan_id,a,d,p->>'reference',r.id);
    if r.status='pending' and (r.recorded_by=me or bl_can('approve_collections')) then update bl_repayments set amount=a,paid_on=d,method=mt,reference=p->>'reference' where id=r.id;
    elsif r.status='approved' then perform bl__need('correct'); perform bl__reason(p); perform bl__undo(r.id,p->>'reason');
      update bl_repayments set status='pending',amount=a,paid_on=d,method=mt,reference=p->>'reference' where id=r.id; perform bl__apply(r.id,me);
    else raise exception 'This entry cannot be edited.'; end if;
  else
    select * into q from bl_savings where id=(p->>'id')::uuid for update; perform bl__need_group(q.group_id); perform bl__live_member(q.member_id);
    if q.kind not in('deposit','withdrawal') or q.method='Paybill' then raise exception 'This entry cannot be edited. Delete or undo it, then record it again.'; end if;
    if q.kind='deposit' then perform bl__dup(ok,q.member_id,null,a,d,p->>'reference',q.id); else a:=-a; end if;
    if q.status='pending' and (q.recorded_by=me or bl_can('approve_collections')) then null;
    elsif q.status='approved' then perform bl__need('correct'); perform bl__reason(p); perform bl__credit(q.member_id,a-q.amount);
    else raise exception 'This entry cannot be edited.'; end if;
    update bl_savings set amount=a,saved_on=d,method=mt,reference=p->>'reference',reason=coalesce(nullif(p->>'reason',''),reason) where id=q.id;
  end if;
  perform bl__log('edit_'||(p->>'kind'),p->>'kind',p->>'id',p||jsonb_build_object('was',coalesce(r.amount,q.amount),'was_date',coalesce(r.paid_on,q.saved_on))); return '{}'; end $$;

create function bl_a_loan(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('submit_loans'); m bl_members; q jsonb; c text; begin
  select code into c from bl_loans where op_id=(p->>'op_id')::uuid; if found then return jsonb_build_object('code',c); end if;
  select * into m from bl_members where id=(p->>'member_id')::uuid; perform bl__need_group(m.group_id);
  if m.status<>'active' then raise exception 'The member must be approved before applying for a loan.'; end if;
  if m.savings_balance<(select savings_threshold from bl_settings) then raise exception 'The member has not reached the savings needed to qualify.'; end if;
  if exists(select 1 from bl_loans where member_id=m.id and product_code=p->>'product_code' and status in('pending','approved','paying_out')) then raise exception 'This member already has an application for this product waiting. Edit or finish that one.'; end if;
  q:=bl_quote(p->>'product_code',(p->>'principal')::numeric,(p->>'months')::int,p->>'frequency');
  insert into bl_loans(op_id,member_id,group_id,product_code,product_name,principal,months,frequency,periods,monthly_rate,interest,total_payable,installment,processing_fee,purpose,applied_on,applied_by)
  values((p->>'op_id')::uuid,m.id,m.group_id,p->>'product_code',q->>'name',(p->>'principal')::numeric,(p->>'months')::int,p->>'frequency',(q->>'periods')::int,(q->>'rate')::numeric,
    (q->>'interest')::numeric,(q->>'total')::numeric,(q->>'installment')::numeric,(q->>'fee')::numeric,p->>'purpose',bl__date(p->>'date'),me) returning code into c;
  perform bl__log('apply_loan','loan',c,p||q); return jsonb_build_object('code',c); end $$;

create function bl_a_loan_edit(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('submit_loans'); l bl_loans; q jsonb; begin
  select * into l from bl_loans where id=(p->>'id')::uuid for update; perform bl__need_group(l.group_id);
  if l.status not in('pending','approved') then raise exception 'Only a loan that has not been paid out can be edited.'; end if;
  if not (bl_can('manage') or (l.status='pending' and l.applied_by=me)) then raise exception 'You do not have permission to do this.'; end if;
  q:=bl_quote(p->>'product_code',(p->>'principal')::numeric,(p->>'months')::int,p->>'frequency');
  update bl_loans set product_code=p->>'product_code',product_name=q->>'name',principal=(p->>'principal')::numeric,months=(p->>'months')::int,frequency=p->>'frequency',periods=(q->>'periods')::int,
    monthly_rate=(q->>'rate')::numeric,interest=(q->>'interest')::numeric,total_payable=(q->>'total')::numeric,installment=(q->>'installment')::numeric,processing_fee=(q->>'fee')::numeric,
    purpose=p->>'purpose',applied_on=bl__date(p->>'date'),status='pending',approved_by=null,approved_at=null where id=l.id;   -- changed terms must be approved again
  perform bl__log('edit_loan','loan',l.code,p||jsonb_build_object('was',l.principal)); return jsonb_build_object('code',l.code);
exception when unique_violation then raise exception 'This member already has an application for that product waiting.'; end $$;

create function bl_a_loan_review(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('approve_loans'); l bl_loans; st text:=p->>'decision'; begin
  select * into l from bl_loans where id=(p->>'id')::uuid for update; perform bl__need_group(l.group_id);
  if not ((st in('approved','rejected') and l.status='pending') or (st='cancelled' and l.status in('pending','approved'))
       or (st='defaulted' and l.status='active') or (st='active' and l.status='defaulted')) then raise exception 'This loan has moved on. Reload to see its current status.'; end if;
  if st in('rejected','cancelled','defaulted') and coalesce(trim(p->>'reason'),'')='' then raise exception 'Give a reason.'; end if;
  update bl_loans set status=st,approved_by=case st when 'approved' then me else approved_by end,approved_at=case st when 'approved' then now() else approved_at end,
    notes=coalesce(nullif(p->>'reason',''),notes) where id=l.id;
  perform bl__log('loan_'||st,'loan',l.code,p); return '{}'; end $$;

create function bl_a_disburse(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('disburse'); l bl_loans; begin
  select * into l from bl_loans where id=(p->>'id')::uuid for update; perform bl__need_group(l.group_id);
  if l.status<>'approved' then raise exception 'Only an approved loan can be disbursed.'; end if;
  if coalesce(p->>'fee_method','') not in('deducted','upfront') then raise exception 'Say how the processing fee is paid.'; end if;
  if coalesce(p->>'method','') not in('Cash','M-Pesa','Bank') then raise exception 'Select how the money was sent.'; end if;
  if p->>'method'<>'Cash' and coalesce(trim(p->>'reference'),'')='' then raise exception 'Enter the transaction code.'; end if;
  perform bl__activate(l.id,p->>'fee_method',p->>'method',p->>'reference',bl__date(p->>'date'),me);
  perform bl__log('disburse_loan','loan',l.code,p); return '{}'; end $$;

create function bl_a_remit(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); g uuid:=(p->>'group_id')::uuid; d date:=bl__date(p->>'date'); s numeric; r numeric; ok boolean:=(p->>'matched')::boolean; i uuid; begin
  if coalesce(p->>'id','')<>'' then
    perform bl__need('correct'); perform bl__need_group((select group_id from bl_remittances where id=(p->>'id')::uuid)); update bl_remittances set status='confirmed',confirmed_by=me,confirmed_at=now() where id=(p->>'id')::uuid and status='pending' returning id into i;
    if i is null then raise exception 'This remittance was already confirmed.'; end if;
  else
    perform bl__need_group(g); if ok is null then raise exception 'Confirm whether the SMS amount matches.'; end if;
    select coalesce(sum(amount),0) into s from bl_savings where group_id=g and saved_on=d and kind='deposit' and status in('pending','approved') and method='Meeting';
    select coalesce(sum(amount),0) into r from bl_repayments where group_id=g and paid_on=d and status in('pending','approved') and method='Meeting';
    if s+r=0 then raise exception 'There are no meeting records for this group and date.'; end if;
    if not coalesce((p->>'confirm')::boolean,false) and exists(select 1 from bl_remittances where group_id=g and meeting_date=d and status<>'deleted') then raise exception using errcode='BL001',message='A remittance for this group and date is already logged.'; end if;
    insert into bl_remittances(group_id,meeting_date,total_savings,total_repayments,grand_total,amount_matched,actual_amount,reference,logged_by)
    values(g,d,s,r,s+r,ok,case when ok then s+r else bl__money(p->>'actual_amount') end,p->>'reference',me) returning id into i;
  end if;
  perform bl__log('remittance','remittance',i::text,p); return '{}'; end $$;

create function bl_a_expense(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('manage'); i uuid:=nullif(p->>'id','')::uuid; e bl_expenses; b uuid:=coalesce(bl_my_branch(),nullif(p->>'branch_id','')::uuid); begin
  if bl_can('admin') then b:=nullif(p->>'branch_id','')::uuid; end if;
  if i is not null then select * into e from bl_expenses where id=i and not deleted for update;
    if e.id is null or (not bl_sees_all() and e.branch_id is distinct from bl_my_branch()) then raise exception 'That expense is not in your branch.'; end if; end if;
  if (p->>'delete')::boolean then update bl_expenses set deleted=true where id=i;
  else
    if coalesce(p->>'category','')='' then raise exception 'Select a category.'; end if;
    if not coalesce((p->>'confirm')::boolean,false) and exists(select 1 from bl_expenses where not deleted and id is distinct from i and spent_on=bl__date(p->>'date') and category=p->>'category' and amount=bl__money(p->>'amount') and branch_id is not distinct from b) then
      raise exception using errcode='BL001',message='The same expense is already recorded for this date.'; end if;
    if i is null then insert into bl_expenses(branch_id,spent_on,category,description,amount,recorded_by) values(b,bl__date(p->>'date'),p->>'category',p->>'description',bl__money(p->>'amount'),me) returning id into i;
    else update bl_expenses set branch_id=b,spent_on=bl__date(p->>'date'),category=p->>'category',description=p->>'description',amount=bl__money(p->>'amount') where id=i; end if; end if;
  perform bl__log(case when (p->>'delete')::boolean then 'delete_expense' else 'expense' end,'expense',i::text,p||jsonb_build_object('amount',coalesce(p->>'amount',e.amount::text))); return '{}'; end $$;

create function bl_a_staff(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('admin'); i uuid:=nullif(p->>'id','')::uuid; begin
  if nullif(p->>'branch_id','') is not null and not exists(select 1 from bl_branches where id=(p->>'branch_id')::uuid and status='active') then raise exception 'That branch is closed.'; end if;
  if p->>'role' in('supervisor','loan_officer') and (i is null or p?'branch_id') and nullif(p->>'branch_id','') is null then raise exception 'Select the branch this person works in.'; end if;
  if i is null then
    if not exists(select 1 from auth.users where id=(p->>'auth_user_id')::uuid and lower(email)=lower(p->>'email')) then raise exception 'The sign-in account could not be verified. If this email already has an account, link it from the SQL Editor.'; end if;
    insert into bl_staff(auth_user_id,full_name,email,phone,role,branch_id) values((p->>'auth_user_id')::uuid,trim(p->>'full_name'),lower(p->>'email'),p->>'phone',p->>'role',nullif(p->>'branch_id','')::uuid) returning id into i;
  else
    if i=me and (coalesce(p->>'status','active')<>'active' or p->>'role' not in('admin','ceo')) then raise exception 'You cannot remove your own administrator access.'; end if;
    if nullif(p->>'branch_id','') is not null and exists(select 1 from bl_groups where officer_id=i and status in('active','pending') and branch_id<>(p->>'branch_id')::uuid) then raise exception 'This person still has groups in another branch. Transfer their book first.'; end if;
    update bl_staff set branch_id=case when p?'branch_id' then nullif(p->>'branch_id','')::uuid else branch_id end,full_name=coalesce(nullif(p->>'full_name',''),full_name),phone=coalesce(p->>'phone',phone),role=coalesce(p->>'role',role),
      status=coalesce(p->>'status',status),perms=coalesce(p->'perms',perms) where id=i;
  end if;
  perform bl__log('save_staff','staff',i::text,p); return jsonb_build_object('id',i);
exception when unique_violation then raise exception 'That email is already a staff account.'; end $$;
create function bl_a_profile(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need(null); begin
  if coalesce(trim(p->>'full_name'),'')='' then raise exception 'Your name is required.'; end if;
  update bl_staff set full_name=trim(p->>'full_name'),phone=p->>'phone' where id=me; return '{}'; end $$;
create function bl_a_transfer(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('admin'); n int; begin
  if p->>'from'=p->>'to' then raise exception 'Choose two different officers.'; end if;
  if not exists(select 1 from bl_staff where id=(p->>'to')::uuid and status='active') then raise exception 'Select an active officer.'; end if;
  if exists(select 1 from bl_groups g,bl_staff t where t.id=(p->>'to')::uuid and t.branch_id is not null and g.branch_id<>t.branch_id and g.status<>'deleted' and g.officer_id=(p->>'from')::uuid and (coalesce(p->>'group_id','')='' or g.id=(p->>'group_id')::uuid)) then raise exception 'The new officer works in a different branch from some of these groups.'; end if;
  update bl_groups set officer_id=(p->>'to')::uuid where status<>'deleted' and officer_id=(p->>'from')::uuid and (coalesce(p->>'group_id','')='' or id=(p->>'group_id')::uuid);
  get diagnostics n=row_count; if n=0 then raise exception 'That officer has no groups to transfer.'; end if;
  perform bl__log('transfer_book','staff',p->>'from',p); return jsonb_build_object('groups',n); end $$;

create function bl_a_settings(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('admin'); begin
  update bl_settings set business_name=p->>'business_name',paybill_number=p->>'paybill_number',receipt_footer=p->>'receipt_footer',
    registration_fee=(p->>'registration_fee')::numeric,savings_threshold=(p->>'savings_threshold')::numeric,payouts_enabled=(p->>'payouts_enabled')::boolean;
  perform bl__log('update_settings','settings','1',p); return '{}'; end $$;
create function bl_a_product(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('admin'); begin   -- existing loans keep the terms they were issued on
  update bl_products set min_amount=(p->>'min_amount')::numeric,max_amount=nullif(p->>'max_amount','')::numeric,monthly_rate=nullif(p->>'monthly_rate','')::numeric,
    min_months=(p->>'min_months')::int,max_months=nullif(p->>'max_months','')::int,fee_flat=coalesce(nullif(p->>'fee_flat','')::numeric,0),
    fee_pct=coalesce(nullif(p->>'fee_pct','')::numeric,0),fee_pct_from=nullif(p->>'fee_pct_from','')::numeric,active=(p->>'active')::boolean where code=p->>'code';
  if not found then raise exception 'Unknown product.'; end if;
  perform bl__log('update_product','product',p->>'code',p); return '{}'; end $$;

-- Paybill money is already in the bank, so a match posts straight to the account.
create function bl__post_paybill(p_id uuid,p_kind text,p_target uuid,p_by uuid) returns void language plpgsql security definer set search_path=public as $$
declare b bl_paybill; l bl_loans; m bl_members; r uuid; d date; fee numeric; left_ numeric; begin
  select * into b from bl_paybill where id=p_id for update; if b.status<>'unmatched' then raise exception 'This payment is already matched.'; end if;
  d:=(b.paid_at at time zone 'Africa/Nairobi')::date;
  if p_kind='loan' then
    select * into l from bl_loans where id=p_target; if l.status not in('active','defaulted') then raise exception 'That loan is not active.'; end if;
    select * into m from bl_members where id=l.member_id;
    insert into bl_repayments(op_id,loan_id,member_id,group_id,amount,paid_on,method,reference,recorded_by) values(gen_random_uuid(),l.id,m.id,l.group_id,b.amount,d,'Paybill',b.trans_id,p_by) returning id into r;
    perform bl__apply(r,p_by); update bl_paybill set matched_to='Loan '||l.code where id=b.id;
  else
    select * into m from bl_members where id=p_target for update; perform bl__live_member(p_target); left_:=b.amount;
    if p_kind='registration' then
      if m.reg_fee_paid then raise exception 'The registration fee is already paid.'; end if; fee:=m.registration_fee;
      if b.amount<fee then raise exception 'The payment is less than the registration fee.'; end if;
      insert into bl_fees(member_id,group_id,kind,amount,paid_on,method,reference,recorded_by) values(m.id,m.group_id,'registration',fee,d,'Paybill',b.trans_id,p_by);
      update bl_members set reg_fee_paid=true where id=m.id; left_:=b.amount-fee;
    end if;
    if left_>0 then insert into bl_savings(op_id,member_id,group_id,kind,amount,saved_on,method,reference,status,recorded_by,reviewed_by,reviewed_at)
      values(gen_random_uuid(),m.id,m.group_id,'deposit',left_,d,'Paybill',b.trans_id,'approved',p_by,p_by,now()); perform bl__credit(m.id,left_); end if;
    update bl_paybill set matched_to=case p_kind when 'registration' then 'Registration fee' else 'Savings' end where id=b.id;
  end if;
  update bl_paybill set status='matched',member_id=m.id,group_id=m.group_id,matched_by=p_by where id=b.id; end $$;
create function bl_a_match(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('manage_paybill'); begin
  if p->>'kind' not in('loan','savings','registration') then raise exception 'Choose where the payment goes.'; end if;
  perform bl__need_group(case when p->>'kind'='loan' then (select group_id from bl_loans where id=(p->>'target')::uuid) else (select group_id from bl_members where id=(p->>'target')::uuid) end);
  perform bl__post_paybill((p->>'id')::uuid,p->>'kind',(p->>'target')::uuid,me); perform bl__log('match_paybill','paybill',p->>'id',p); return '{}'; end $$;
create function bl_a_unmatch(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('manage'); b bl_paybill; x record; begin   -- wrong account: take everything back and return the payment to the waiting list
  perform bl__reason(p); select * into b from bl_paybill where id=(p->>'id')::uuid for update; perform bl__need_group(b.group_id);
  if b.status<>'matched' then raise exception 'This payment is not matched.'; end if; perform bl__live_member(b.member_id);
  for x in select id from bl_repayments where method='Paybill' and reference=b.trans_id and status='approved' loop perform bl__undo(x.id,p->>'reason'); end loop;
  for x in select id,member_id,amount from bl_savings where method='Paybill' and reference=b.trans_id and status='approved' and repayment_id is null loop perform bl__credit(x.member_id,-x.amount); update bl_savings set status='voided',reason=p->>'reason' where id=x.id; end loop;
  if exists(select 1 from bl_fees where method='Paybill' and reference=b.trans_id and not voided) then update bl_fees set voided=true where method='Paybill' and reference=b.trans_id; update bl_members set reg_fee_paid=false where id=b.member_id; end if;
  update bl_paybill set status='unmatched',member_id=null,group_id=null,matched_to=null,matched_by=null where id=b.id;
  perform bl__log('unmatch_paybill','paybill',b.trans_id,p); return '{}'; end $$;

-- ───────────────────────── one round trip: act, then return only what changed ─────────────────────────
create function bl_cache_key() returns text language plpgsql security definer set search_path=public as $$
declare me uuid:=bl_me(); begin
  if me is null then return null; end if;
  insert into bl_device_keys(staff_id) values(me) on conflict do nothing;
  return (select key from bl_device_keys where staff_id=me); end $$;
-- Ledger rows travel as plain lists with one heading row, which roughly halves the download.
create function bl_sv(x bl_savings) returns jsonb language sql immutable set search_path=public as
$$ select jsonb_build_array(x.id,x.member_id,x.group_id,x.kind,x.amount,x.saved_on,x.method,x.reference,x.status,x.reason,x.recorded_by,to_char(x.created_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS')) $$;
create function bl_rp(x bl_repayments) returns jsonb language sql immutable set search_path=public as
$$ select jsonb_build_array(x.id,x.member_id,x.group_id,x.loan_id,x.amount,x.principal,x.interest,x.excess,x.balance_after,x.paid_on,x.method,x.reference,x.status,x.reason,x.recorded_by,to_char(x.created_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS'),to_char(x.reviewed_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS')) $$;
create function bl_load(p_since timestamptz default null) returns jsonb language plpgsql volatile security invoker set search_path=public as $$
declare s timestamptz:=coalesce(p_since,'-infinity'); f date:=bl_today()-35; me uuid:=bl_me(); begin
  if me is null then return jsonb_build_object('me',null); end if;
  return jsonb_build_object('now',now(),'full',p_since is null,'floor',f,'scope',(select md5(coalesce(string_agg(id::text,',' order by id),'')) from bl_groups),'me',(select to_jsonb(x) from bl_staff x where id=me),
   'settings',(select to_jsonb(x) from bl_settings x where updated_at>=s),
   'products',(select jsonb_agg(x order by sort) from bl_products x where exists(select 1 from bl_products where updated_at>=s)),
   'branches',coalesce((select jsonb_agg(x) from bl_branches x where updated_at>=s),'[]'),
   'meetings',coalesce((select jsonb_agg(jsonb_build_object('id',id,'group_id',group_id,'meeting_date',meeting_date,'absent',absent,'recorded_by',recorded_by)) from bl_meetings x where updated_at>=s and (p_since is not null or meeting_date>=f)),'[]'),
   'staff',coalesce((select jsonb_agg(x) from bl_staff x where updated_at>=s),'[]'),
   'groups',coalesce((select jsonb_agg(x) from bl_groups x where updated_at>=s),'[]'),
   'members',coalesce((select jsonb_agg(jsonb_strip_nulls(to_jsonb(x)-'{updated_at,created_by}'::text[])) from bl_members x where updated_at>=s),'[]'),
   'loans',coalesce((select jsonb_agg(jsonb_strip_nulls(to_jsonb(x)-'{op_id,updated_at,approved_by,approved_at,disbursed_by}'::text[])) from bl_loans x where updated_at>=s),'[]'),
   'remittances',coalesce((select jsonb_agg(x) from bl_remittances x where updated_at>=s),'[]'),
   'expenses',coalesce((select jsonb_agg(x) from bl_expenses x where updated_at>=s),'[]'),
   'payouts',coalesce((select jsonb_agg(x) from bl_payouts x where updated_at>=s),'[]'),
   'paybill',coalesce((select jsonb_agg(x) from bl_paybill x where updated_at>=s and (p_since is not null or status='unmatched' or created_at>=f)),'[]'),
   'fees',coalesce((select jsonb_agg(jsonb_strip_nulls(to_jsonb(x)-'{op_id,updated_at,reviewed_by,reviewed_at}'::text[])) from bl_fees x where updated_at>=s and (p_since is not null or paid_on>=f)),'[]'),
   'savings',coalesce((select jsonb_agg(bl_sv(x)) from bl_savings x where updated_at>=s and (p_since is not null or saved_on>=f or status='pending')),'[]'),
   'repayments',coalesce((select jsonb_agg(bl_rp(x)) from bl_repayments x where updated_at>=s and (p_since is not null or paid_on>=f or status='pending')),'[]')); end $$;
create function bl_history(p_member uuid default null,p_from date default null,p_to date default null) returns jsonb language sql stable security invoker set search_path=public as $$
  select jsonb_build_object(
   'savings',coalesce((select jsonb_agg(bl_sv(x)) from bl_savings x where (p_member is null or member_id=p_member) and (p_from is null or saved_on>=p_from) and (p_to is null or saved_on<=p_to)),'[]'),
   'fees',coalesce((select jsonb_agg(x) from bl_fees x where (p_member is null or member_id=p_member) and (p_from is null or paid_on>=p_from) and (p_to is null or paid_on<=p_to)),'[]'),
   'repayments',coalesce((select jsonb_agg(bl_rp(x)) from bl_repayments x where (p_member is null or member_id=p_member) and (p_from is null or paid_on>=p_from) and (p_to is null or paid_on<=p_to)),'[]')) $$;
create function bl_scope_ids() returns jsonb language sql stable security invoker set search_path=public as $$ select coalesce(jsonb_agg(id),'[]') from bl_groups $$;
create function bl_do(p_action text,p jsonb,p_since timestamptz) returns jsonb language plpgsql security invoker set search_path=public as $$
declare r jsonb; begin
  case p_action
    when 'group' then r:=bl_a_group(p); when 'review' then r:=bl_a_review(p); when 'member' then r:=bl_a_member(p); when 'regfee' then r:=bl_a_regfee(p);
    when 'member_status' then r:=bl_a_member_status(p); when 'meeting' then r:=bl_a_meeting(p); when 'saving' then r:=bl_a_saving(p); when 'withdraw' then r:=bl_a_withdraw(p);
    when 'repay' then r:=bl_a_repay(p); when 'review_money' then r:=bl_a_review_money(p); when 'void' then r:=bl_a_void(p); when 'loan' then r:=bl_a_loan(p);
    when 'loan_review' then r:=bl_a_loan_review(p); when 'disburse' then r:=bl_a_disburse(p); when 'remit' then r:=bl_a_remit(p); when 'expense' then r:=bl_a_expense(p);
    when 'staff' then r:=bl_a_staff(p); when 'profile' then r:=bl_a_profile(p); when 'transfer' then r:=bl_a_transfer(p); when 'settings' then r:=bl_a_settings(p);
    when 'product' then r:=bl_a_product(p); when 'match' then r:=bl_a_match(p); when 'unmatch' then r:=bl_a_unmatch(p);
    when 'branch' then r:=bl_a_branch(p); when 'delete' then r:=bl_a_delete(p); when 'edit_money' then r:=bl_a_edit_money(p); when 'loan_edit' then r:=bl_a_loan_edit(p);
    when 'offset' then r:=bl_a_offset(p); when 'exit' then r:=bl_a_exit(p);
    else raise exception 'Unknown action.'; end case;
  return jsonb_build_object('result',r,'delta',bl_load(p_since)); end $$;

-- ───────────────────────── M-Pesa (service role, except bl_payout_begin) ─────────────────────────
-- Account number the customer types: loan code (BL-00001), or national ID / phone for their single open loan;
-- SAV + ID for savings, REG + ID for the registration fee. Anything unclear waits in Paybill Payments.
create function bl_paybill_receive(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare i uuid; ref text:=upper(regexp_replace(coalesce(p->>'account',''),'\s','','g')); k text:='loan'; t uuid; m uuid; n int; begin
  insert into bl_paybill(trans_id,amount,account_ref,phone,payer_name,paid_at)
  values(p->>'trans_id',(p->>'amount')::numeric,p->>'account',p->>'phone',p->>'name',to_timestamp(p->>'time','YYYYMMDDHH24MISS')::timestamp at time zone 'Africa/Nairobi')
  on conflict(trans_id) do nothing returning id into i;
  if i is null then return '{"duplicate":true}'; end if;
  if ref ~ '^SAV' then k:='savings'; ref:=regexp_replace(ref,'^SAV[-_]?',''); elsif ref ~ '^REG' then k:='registration'; ref:=regexp_replace(ref,'^REG[-_]?',''); end if;
  if k='loan' then select id into t from bl_loans where replace(code,'-','')=replace(ref,'-','') and status in('active','defaulted'); end if;
  if t is null and ref<>'' then
    select count(*),(array_agg(id))[1] into n,m from bl_members where status in('active','pending') and (upper(national_id)=ref or phone=bl_phone(ref));
    if n=1 then
      if k<>'loan' then t:=m; else select count(*),(array_agg(id))[1] into n,t from bl_loans where member_id=m and status in('active','defaulted'); if n<>1 then t:=null; end if; end if;
    end if;
  end if;
  if t is not null then begin perform bl__post_paybill(i,k,t,null); exception when raise_exception then null; end; end if;
  return (select jsonb_build_object('status',status) from bl_paybill where id=i); end $$;

create function bl_payout_begin(p_loan uuid,p_fee_method text) returns jsonb language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('disburse'); l bl_loans; m bl_members; a numeric; i uuid; begin
  if not (select payouts_enabled from bl_settings) then raise exception 'M-Pesa payouts are switched off in Settings.'; end if;
  if p_fee_method is null or p_fee_method not in('deducted','upfront') then raise exception 'Say how the processing fee is paid.'; end if;
  select * into l from bl_loans where id=p_loan for update; perform bl__need_group(l.group_id);
  if l.status<>'approved' then raise exception 'Only an approved loan can be paid out.'; end if;
  select * into m from bl_members where id=l.member_id; a:=l.principal-case p_fee_method when 'deducted' then l.processing_fee else 0 end;
  insert into bl_payouts(loan_id,amount,phone,fee_method,requested_by) values(l.id,a,m.phone,p_fee_method,me) returning id into i;
  update bl_loans set status='paying_out' where id=l.id; perform bl__log('payout_requested','loan',l.code,jsonb_build_object('amount',a,'phone',m.phone));
  return jsonb_build_object('id',i,'amount',a,'phone','254'||substr(m.phone,2),'code',l.code); end $$;
create function bl_payout_update(p_id uuid,p_conversation text,p_status text,p_receipt text,p_detail text) returns void language plpgsql security definer set search_path=public as $$
declare o bl_payouts; begin
  select * into o from bl_payouts where id=p_id for update;
  if not found or o.status in('paid','failed') then return; end if;
  if p_status='sent' and o.status<>'queued' then return; end if;
  update bl_payouts set status=p_status,conversation_id=coalesce(p_conversation,conversation_id),receipt=coalesce(p_receipt,receipt),detail=p_detail where id=o.id;
  if p_status='paid' then perform bl__activate(o.loan_id,o.fee_method,'M-Pesa',p_receipt,bl_today(),o.requested_by);
  elsif p_status='failed' then update bl_loans set status='approved' where id=o.loan_id and status='paying_out'; end if;
  perform bl__log('payout_'||p_status,'payout',o.id::text,jsonb_build_object('receipt',p_receipt,'detail',p_detail)); end $$;
-- When M-Pesa gave no clear answer, an administrator checks the M-Pesa statement and settles it by hand.
create function bl_payout_resolve(p_id uuid,p_paid boolean,p_receipt text) returns void language plpgsql security definer set search_path=public as $$
declare me uuid:=bl__need('admin'); begin
  if not exists(select 1 from bl_payouts where id=p_id and (status='unknown' or (status in('queued','sent') and updated_at<now()-interval '10 minutes'))) then raise exception 'M-Pesa is still processing this payout.'; end if;
  if p_paid and coalesce(trim(p_receipt),'')='' then raise exception 'Enter the M-Pesa receipt from the statement.'; end if;
  perform bl_payout_update(p_id,null,case when p_paid then 'paid' else 'failed' end,p_receipt,'Checked against the M-Pesa statement'); end $$;

-- An administrator gives a staff member a new password when they are locked out. Works without any email service.
create function bl_set_password(p_staff uuid,p_password text) returns void language plpgsql security definer set search_path=public,extensions as $$
declare me uuid:=bl__need('admin'); u uuid; begin
  if length(coalesce(p_password,''))<8 then raise exception 'The password must have at least 8 characters.'; end if;
  select auth_user_id into u from bl_staff where id=p_staff; if u is null then raise exception 'This person has no sign-in account.'; end if;
  update auth.users set encrypted_password=crypt(p_password,gen_salt('bf',10)),email_confirmed_at=coalesce(email_confirmed_at,now()),updated_at=now() where id=u;
  if not found then raise exception 'The sign-in account was not found.'; end if;
  if p_staff<>me then begin delete from auth.sessions where user_id=u; exception when insufficient_privilege then null; end; end if;   -- sign them out everywhere
  perform bl__log('reset_password','staff',p_staff::text); end $$;

-- Run by hand in the SQL Editor after creating the user under Authentication > Users.
create function bl_make_admin(p_email text,p_name text) returns text language plpgsql security definer set search_path=public as $$
declare u uuid; begin select id into u from auth.users where lower(email)=lower(p_email);
  if u is null then raise exception 'Create this user under Authentication > Users first.'; end if;
  insert into bl_staff(auth_user_id,full_name,email,role) values(u,p_name,lower(p_email),'admin')
    on conflict(email) do update set auth_user_id=u,role='admin',status='active'; return 'Administrator ready: '||p_email; end $$;

-- ───────────────────────── who may call what ─────────────────────────
do $$ declare f record; begin
  for f in select oid::regprocedure s,proname n from pg_proc where pronamespace='public'::regnamespace and proname like 'bl\_%' loop
    execute format('revoke all on function %s from public, anon, authenticated',f.s);
    if f.n like 'bl\_a\_%' or f.n in('bl_do','bl_load','bl_history','bl_me','bl_can','bl_sees_all','bl_scope_groups','bl_today','bl_my_branch','bl_scope_ids','bl_cache_key','bl_set_password','bl_sv','bl_rp','bl_payout_begin','bl_payout_resolve') then
      execute format('grant execute on function %s to authenticated',f.s); end if;
    if f.n in('bl_paybill_receive','bl_payout_update') then execute format('grant execute on function %s to service_role',f.s); end if;
  end loop; end $$;

-- Live updates between devices
do $$ begin
  if exists(select 1 from pg_publication where pubname='supabase_realtime') then
    alter publication supabase_realtime add table bl_pulse; end if; end $$;
commit;
