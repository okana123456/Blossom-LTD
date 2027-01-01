-- Empower to Blossom Ltd: branches replace teams. Run once in Blossom's SQL Editor. Safe to run again.
-- It changes no member, loan, savings or payment record. New projects do not need it: 01-blossom-setup.sql already includes it.
begin;
do $$ begin
  if to_regclass('public.bl_branches') is null or to_regprocedure('public.bl_set_password(uuid,text)') is null then
    raise exception 'This is not the Blossom database, or it has an older setup. Stop and check the project name.'; end if; end $$;
alter table bl_audit add column if not exists branch_id uuid references bl_branches;
alter table bl_branches add column if not exists email text, add column if not exists manager_name text, add column if not exists address text, add column if not exists notes text;
create index if not exists bl_groups_branch_id_idx on bl_groups(branch_id);
create index if not exists bl_audit_branch_id_id_idx on bl_audit(branch_id,id);

create or replace function bl_scope_groups() returns setof uuid language sql stable security definer set search_path=public as $$
  select g.id from bl_groups g join bl_staff me on me.auth_user_id=auth.uid() and me.status='active'
  where me.role in('admin','ceo') or (me.role='branch_manager' and (me.branch_id is null or g.branch_id=me.branch_id)) or g.officer_id=me.id or g.created_by=me.id and g.officer_id is null
     or (me.role='supervisor' and g.branch_id=me.branch_id) $$;

create or replace function bl__entity_branch(p_entity text,p_id text,p_detail jsonb) returns uuid language plpgsql stable security definer set search_path=public as $$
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

create or replace function bl__log(p_action text,p_entity text,p_id text,p_detail jsonb default null) returns void language sql security definer set search_path=public as $$
  insert into bl_audit(staff_id,staff_name,action,branch_id,entity,entity_id,detail)
  select s.id,coalesce(s.full_name,'M-Pesa'),p_action,bl__entity_branch(p_entity,p_id,p_detail),p_entity,p_id,p_detail from (select 1) x left join bl_staff s on s.id=bl_me();
  update bl_pulse set at=now() $$;

create or replace function bl_a_staff(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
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

create or replace function bl_a_branch(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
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

revoke all on function bl__entity_branch(text,text,jsonb) from public, anon, authenticated;
-- Older log entries get their branch.
update bl_audit set branch_id=bl__entity_branch(entity,entity_id,detail) where branch_id is null;
-- While there is only one branch, supervisors and loan officers without a branch belong to it.
update bl_staff set branch_id=(select id from bl_branches where status='active')
  where branch_id is null and role in('supervisor','loan_officer') and (select count(*) from bl_branches where status='active')=1;
update bl_pulse set at=now();
commit;
select 'Branches are ready' as result,(select count(*) from bl_branches where status='active') as open_branches,
  (select count(*) from bl_staff where branch_id is null and role in('supervisor','loan_officer') and status='active') as staff_still_needing_a_branch;
