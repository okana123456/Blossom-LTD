-- Empower to Blossom Ltd | 03 - Shares and annual dividends
-- Run once in Blossom after the branch migration.
begin;
create table if not exists public.bl_shares (
  id uuid primary key default gen_random_uuid(),
  op_id uuid not null unique,
  member_id uuid not null references public.bl_members,
  amount numeric(14,2) not null check (amount > 0),
  paid_on date not null,
  method text not null check (method in ('Cash','M-Pesa','Bank')),
  reference text,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  recorded_by uuid not null references public.bl_staff,
  recorded_at timestamptz not null default now(),
  reviewed_by uuid references public.bl_staff,
  reviewed_at timestamptz
);
create index if not exists bl_shares_member_date on public.bl_shares(member_id,paid_on);
create unique index if not exists bl_shares_reference on public.bl_shares(method,lower(reference))
  where reference is not null and status <> 'rejected';

create table if not exists public.bl_dividends (
  member_id uuid not null references public.bl_members,
  year int not null,
  balance numeric(16,2) not null,
  amount numeric(16,2) not null check (amount > 0),
  approved_by uuid not null references public.bl_staff,
  approved_at timestamptz not null default now(),
  paid_on date,
  method text check (method in ('Cash','M-Pesa','Bank')),
  reference text,
  paid_by uuid references public.bl_staff,
  primary key (member_id,year)
);
create unique index if not exists bl_dividends_reference on public.bl_dividends(method,lower(reference))
  where reference is not null;
alter table public.bl_shares enable row level security;
alter table public.bl_dividends enable row level security;
revoke all on public.bl_shares,public.bl_dividends from public,anon,authenticated;

-- A contribution earns from its payment date, inclusive. Round once per member.
create or replace function public.bl_share_year(p_year int)
returns table(member_id uuid,balance numeric,dividend numeric)
language sql stable set search_path=public as $$
  with dates as (
    select make_date(p_year,1,1) as start_day, make_date(p_year+1,1,1) as next_day
  )
  select s.member_id, sum(s.amount),
    round(sum(s.amount * (next_day - greatest(s.paid_on,start_day))) * 0.10 / (next_day-start_day),2)
  from bl_shares s cross join dates
  where s.status='approved' and s.paid_on < next_day
  group by s.member_id, start_day, next_day
$$;

create or replace function public.bl_share_book(p_year int,p_branch uuid default null)
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare me uuid:=bl__need(null);
begin
  if p_year is null or p_year not between 1900 and extract(year from bl_today()) then
    raise exception 'Select a valid calendar year.';
  end if;
  return (
    with members as (
      select m.id,m.group_id from bl_members m join bl_groups g on g.id=m.group_id
      where m.status in ('active','exited') and g.id in (select bl_scope_groups())
        and (p_branch is null or g.branch_id=p_branch)
    ), annual as (
      select * from bl_share_year(p_year)
    ), totals as (
      select member_id,sum(amount) as held from bl_shares where status='approved' group by member_id
    ), due as (
      select member_id,sum(amount) as payable from bl_dividends where paid_on is null group by member_id
    )
    select jsonb_build_object(
      'accounts',coalesce((select jsonb_agg(jsonb_build_object(
        'member_id',m.id,'held',coalesce(t.held,0),'payable',coalesce(u.payable,0),
        'balance',coalesce(d.balance,a.balance,0),'dividend',coalesce(d.amount,a.dividend,0),
        'approved',d.approved_at is not null,'paid_on',d.paid_on,'method',d.method,'reference',d.reference
      )) from members m left join annual a on a.member_id=m.id
        left join totals t on t.member_id=m.id left join due u on u.member_id=m.id
        left join bl_dividends d on d.member_id=m.id and d.year=p_year
        where t.held is not null), '[]'::jsonb),
      'entries',coalesce((select jsonb_agg(jsonb_build_object(
        'id',s.id,'member_id',s.member_id,'amount',s.amount,'paid_on',s.paid_on,
        'method',s.method,'reference',s.reference,'status',s.status,'recorded_by',s.recorded_by
      ) order by s.paid_on desc,s.recorded_at desc)
      from bl_shares s join members m on m.id=s.member_id
      where extract(year from s.paid_on)=p_year or s.status='pending'), '[]'::jsonb),
      'first_year',coalesce((select min(extract(year from s.paid_on)) from bl_shares s
        join members m on m.id=s.member_id),extract(year from bl_today()))
    )
  );
end $$;

create or replace function public.bl_share_action(p_action text,p jsonb)
returns void language plpgsql security definer set search_path=public as $$
declare
  me uuid:=bl__need(null);
  m bl_members;
  entry bl_shares;
  y int:=(p->>'year')::int;
  day_paid date;
  payment_method text:=p->>'method';
  ref text:=nullif(trim(p->>'reference'),'');
  value numeric;
  holding numeric;
  action_id uuid;
begin
  -- Serialize contributions, reviews and year-end approvals for this member.
  select * into m from bl_members where id=(p->>'member_id')::uuid for update;
  perform bl__need_group(m.group_id);
  if m.status not in ('active','exited') then raise exception 'Select an approved member.'; end if;
  if p_action in ('record','pay') then
    if coalesce(p->>'date','')='' then raise exception 'Enter a payment date.'; end if;
    day_paid:=bl__date(p->>'date');
    if payment_method is null or payment_method not in ('Cash','M-Pesa','Bank') then
      raise exception 'Select a payment method.';
    end if;
    if payment_method<>'Cash' and ref is null then raise exception 'Enter the transaction code.'; end if;
  end if;
  if p_action='record' then
    perform bl__need('record_savings');
    if m.status<>'active' then raise exception 'Only active members can buy shares.'; end if;
    if day_paid<m.registered_on then raise exception 'The payment predates member registration.'; end if;
    value:=bl__money(p->>'amount');
    action_id:=(p->>'op_id')::uuid;
    if exists(select 1 from bl_shares where op_id=action_id and member_id=m.id) then return; end if;
    if exists(select 1 from bl_dividends where member_id=m.id and year>=extract(year from day_paid)) then
      raise exception 'This contribution would change an approved dividend.';
    end if;
    if exists(select 1 from bl_shares where member_id=m.id and paid_on=day_paid
      and amount=value and method=payment_method and reference is not distinct from ref and status<>'rejected') then
      raise exception 'This share contribution is already recorded.';
    end if;
    insert into bl_shares(op_id,member_id,amount,paid_on,method,reference,recorded_by)
      values(action_id,m.id,value,day_paid,payment_method,ref,me);
  elsif p_action in ('approve','reject') then
    perform bl__need('approve_collections');
    select * into entry from bl_shares where id=(p->>'id')::uuid and member_id=m.id;
    if entry.id is null or entry.status<>'pending' then raise exception 'This contribution is no longer pending.'; end if;
    if p_action='approve' and exists(select 1 from bl_dividends where member_id=m.id and year>=extract(year from entry.paid_on)) then
      raise exception 'This contribution would change an approved dividend.';
    end if;
    update bl_shares set status=case when p_action='approve' then 'approved' else 'rejected' end,
      reviewed_by=me,reviewed_at=now() where id=entry.id;
    value:=entry.amount;
    day_paid:=entry.paid_on;
    action_id:=entry.id;
  elsif p_action in ('dividend','pay') then
    perform bl__need('admin');
    if y is null or y not between 1900 and extract(year from bl_today())-1 then
      raise exception 'Dividends can only be approved or paid for a completed calendar year.';
    end if;
    if p_action='dividend' then
      if exists(select 1 from bl_shares where member_id=m.id and status='pending' and paid_on<make_date(y+1,1,1)) then
        raise exception 'Review pending contributions before approving this dividend.';
      end if;
      select a.balance,a.dividend into holding,value from bl_share_year(y) a where a.member_id=m.id;
      if coalesce(value,0)<=0 then raise exception 'There is no dividend to approve.'; end if;
      if value is distinct from (p->>'amount')::numeric then raise exception 'The dividend changed. Refresh and check the new amount.'; end if;
      insert into bl_dividends(member_id,year,balance,amount,approved_by) values(m.id,y,holding,value,me);
    else
      if day_paid<make_date(y+1,1,1) then raise exception 'Payment must follow the end of the dividend year.'; end if;
      update bl_dividends set paid_on=day_paid,method=payment_method,reference=ref,paid_by=me
        where member_id=m.id and year=y and paid_on is null returning amount into value;
      if not found then raise exception 'No unpaid approved dividend for this year.'; end if;
    end if;
  else
    raise exception 'Unknown share action.';
  end if;
  perform bl__log('share_'||p_action,'member',m.id::text,jsonb_build_object(
    'amount',value,'date',day_paid,'year',y,'entry',action_id,'method',payment_method,'reference',ref));
exception when unique_violation then
  raise exception 'This transaction or annual dividend has already been recorded.';
end $$;

revoke all on function public.bl_share_year(int),public.bl_share_book(int,uuid),public.bl_share_action(text,jsonb)
  from public,anon,authenticated;
grant execute on function public.bl_share_book(int,uuid),public.bl_share_action(text,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
select 'Shares and 10% annual dividends ready' as result;
