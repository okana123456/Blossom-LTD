// Destructive test: run only on an empty local Postgres with local-supabase.sql and 01-blossom-setup.sql loaded.
const {Pool}=require('pg'),A=require('assert'),{randomUUID:U}=require('crypto'),R=require('../rules.js');
const pool=new Pool({connectionString:process.env.TEST_DATABASE_URL});
const Q=async(s,a)=>(await pool.query(s,a)).rows;
async function as(uid,sql,a=[]){const c=await pool.connect();try{await c.query('begin');await c.query(`select set_config('request.jwt.claim.sub',$1,true)`,[uid==='svc'?'':uid||'']);await c.query('set local role '+(uid==='svc'?'service_role':uid?'authenticated':'anon'));const r=await c.query(sql,a);await c.query('commit');return r.rows;}catch(e){await c.query('rollback');throw e;}finally{c.release();}}
const go=async(u,act,p)=>(await as(u,'select bl_do($1,$2,null) x',[act,p]))[0].x.result, no=(pr,re)=>A.rejects(pr,re);
const user=async e=>(await Q('insert into auth.users(email,password) values($1,$2) returning id',[e,'pass12345']))[0].id;
(async()=>{
  const adm=await user('admin@x.co');await Q(`select bl_make_admin('admin@x.co','Test Admin')`);
  const o1=await user('o1@x.co'),o2=await user('o2@x.co'),out=await user('stranger@x.co');
  const br=(await Q('select id from bl_branches'))[0].id,s1=(await go(adm,'staff',{branch_id:br,auth_user_id:o1,email:'o1@x.co',full_name:'Officer One',role:'loan_officer'})).id,s2=(await go(adm,'staff',{branch_id:br,auth_user_id:o2,email:'o2@x.co',full_name:'Officer Two',role:'loan_officer'})).id;
  const g1=(await go(adm,'group',{group_number:1,name:'Umoja',officer_id:s1,meeting_day:'Monday'})).id,g2=(await go(adm,'group',{group_number:2,name:'Tumaini',officer_id:s2})).id;
  const kin=[{full_name:'Kin',phone:'0700000000'}],M=async(u,n,g,x={})=>(await go(u,'member',{full_name:n,national_id:String(n.length*1111+n.charCodeAt(0)),phone:'0712345678',group_id:g,next_of_kin:kin,confirm:true,...x})).id;
  // rules enforced by the database
  for(const p of await Q('select * from bl_products')){const pp={...p,monthly_rate:p.monthly_rate??5};if(p.monthly_rate==null){await no(Q(`select bl_quote('advance',5000,1,'monthly')`),/interest rate/);await go(adm,'product',{...p,monthly_rate:5,active:true});}
    for(let i=0;i<400;i++){const a=500+Math.floor(Math.random()*40000),m=1+Math.floor(Math.random()*13),f=i%2?'weekly':'monthly',j=R.quote(pp,a,m,f);let d;try{d=(await Q('select bl_quote($1,$2,$3,$4) x',[p.code,a,m,f]))[0].x;}catch(e){A(j.error,`${p.code} ${a} ${m}: only DB refused: ${e.message}`);continue;}A(!j.error,`${p.code} ${a} ${m}: only browser refused`);for(const k of['interest','periods','total','installment','fee'])A.equal(Number(d[k]),j[k],`${p.code} ${a} ${m} ${k}`);}}
  for(let i=0;i<300;i++){const s=R.addDays('2026-01-01',Math.floor(Math.random()*700)),k=1+Math.floor(Math.random()*24);A.equal((await Q(`select bl__due($1,'monthly',$2)::text d`,[s,k]))[0].d,R.dueDate(s,'monthly',k));}
  console.log('✓ database and browser agree on 1,500 random quotes and dates');
  const m=await M(o1,'Mary Wanjiku',g1,{fee_method:'Cash'});A.equal((await Q('select status,reg_fee_paid,registration_fee::int f from bl_members where id=$1',[m]))[0].f,600);
  await no(go(o1,'loan',{op_id:U(),member_id:m,product_code:'jikuze',principal:10000,months:3,frequency:'monthly'}),/approved before/);
  await no(go(o1,'review',{kind:'member',id:m,approve:true}),/permission/);await go(adm,'review',{kind:'member',id:m,approve:true});
  await no(M(o1,'Mary Wanjiku',g1),/already belongs/);await no(M(o1,'Other',g2),/portfolio/);
  const L=async(id)=>(await Q('select * from bl_loans where id=$1',[id]))[0],lid=async c=>(await Q('select id from bl_loans where code=$1',[c]))[0].id;
  const op=U(),c1=(await go(o1,'loan',{op_id:op,member_id:m,product_code:'jikuze',principal:10000,months:3,frequency:'monthly'})).code;A.equal((await go(o1,'loan',{op_id:op,member_id:m,product_code:'jikuze',principal:10000,months:3,frequency:'monthly'})).code,c1);
  const l=await lid(c1);await no(go(o1,'loan_review',{id:l,decision:'approved'}),/permission/);await no(go(adm,'disburse',{id:l,fee_method:'deducted',method:'Cash'}),/approved loan/);
  await go(adm,'loan_review',{id:l,decision:'approved'});await go(adm,'disburse',{id:l,fee_method:'deducted',method:'M-Pesa',reference:'ABC'});await no(go(adm,'disburse',{id:l,fee_method:'deducted',method:'Cash'}),/approved loan/);
  A.equal(Number((await L(l)).amount_disbursed),9800);
  // money
  const mt={op_id:U(),group_id:g1,savings:[{op_id:U(),member_id:m,amount:500}],repayments:[{op_id:U(),loan_id:l,amount:3734}]};await go(o1,'meeting',mt);await go(o1,'meeting',mt);A.equal((await Q('select count(*)::int n from bl_repayments'))[0].n,1);
  await no(go(o1,'review_money',{kind:'savings',ids:[],approve:true}),/permission/);
  await go(adm,'remit',{group_id:g1,matched:true});A.equal(Number((await Q('select grand_total from bl_remittances'))[0].grand_total),4234);
  for(const [k,t] of [['savings','bl_savings'],['repayment','bl_repayments']]){const ids=(await Q(`select id from ${t} where status='pending'`)).map(r=>r.id);await go(adm,'review_money',{kind:k,ids,approve:true});await go(adm,'review_money',{kind:k,ids,approve:true});}
  A.equal(Number((await L(l)).paid),3734);A.equal(Number((await Q('select savings_balance b from bl_members where id=$1',[m]))[0].b),500);
  await go(o1,'repay',{op_id:U(),loan_id:l,amount:8000});const rid=(await Q(`select id from bl_repayments where status='pending'`))[0].id;await go(adm,'review_money',{kind:'repayment',ids:[rid],approve:true});
  let x=await L(l);A.equal(x.status,'completed');A.equal(Number(x.paid_interest),1200);A.equal(Number((await Q('select savings_balance b from bl_members where id=$1',[m]))[0].b),1034);
  await go(adm,'void',{kind:'repayment',id:rid,reason:'wrong'});x=await L(l);A.equal(x.status,'active');A.equal(Number(x.paid),3734);A.equal(Number((await Q('select savings_balance b from bl_members where id=$1',[m]))[0].b),500);
  await no(go(adm,'withdraw',{op_id:U(),member_id:m,amount:501}),/only KES 500/);
  console.log('✓ application, approval, disbursement, repayment, overpayment, void, retry safety');
  // paybill
  const pay=async(id,amt,acc)=>(await as('svc','select bl_paybill_receive($1) x',[{trans_id:id,amount:amt,account:acc,phone:'254712345678',name:'MARY',time:'20261230101010'}]))[0].x;
  const nid=(await Q('select national_id n from bl_members where id=$1',[m]))[0].n;
  A.equal((await pay('T1',1000,c1.toLowerCase())).status,'matched');A.equal((await pay('T1',1000,c1)).duplicate,true);A.equal((await pay('T2',100,nid)).status,'matched');A.equal((await pay('T3',50,'SAV'+nid)).status,'matched');A.equal((await pay('T4',600,'REG '+nid)).status,'unmatched');A.equal((await pay('T5',70,'nonsense')).status,'unmatched');
  A.equal(Number((await L(l)).paid),4834);await go(adm,'match',{id:(await Q(`select id from bl_paybill where trans_id='T5'`))[0].id,kind:'savings',target:m});
  await no(as(adm,'select bl_paybill_receive($1)',[{}]),/permission denied/);
  // payouts
  const c2=(await go(o1,'loan',{op_id:U(),member_id:m,product_code:'biashara',principal:20000,months:6,frequency:'weekly'})).code,l2=await lid(c2);await go(adm,'loan_review',{id:l2,decision:'approved'});
  const beg=()=>as(adm,`select bl_payout_begin($1,'deducted') x`,[l2]);await no(beg(),/switched off/);await Q('update bl_settings set payouts_enabled=true');
  const two=await Promise.allSettled([beg(),beg()]);A.equal(two.filter(t=>t.status==='fulfilled').length,1);const p1=two.find(t=>t.status==='fulfilled').value[0].x;A.equal(Number(p1.amount),19600);A.equal(p1.phone,'254712345678');
  const upd=(id,s,r=null)=>as('svc','select bl_payout_update($1,null,$2,$3,null)',[id,s,r]);await upd(p1.id,'failed');A.equal((await L(l2)).status,'approved');
  const p2=(await beg())[0].x;await upd(p2.id,'paid','RCP1');await upd(p2.id,'sent');await upd(p2.id,'paid','RCP1');A.equal((await L(l2)).status,'active');A.equal((await Q(`select count(*)::int n from bl_fees where kind='processing'`))[0].n,2);
  await no(as(adm,'select bl_payout_update($1,null,$2,null,null)',[p2.id,'paid']),/permission denied/);
  console.log('✓ Paybill matching and M-Pesa payouts: no double posting, no double sending');
  // access
  const load=async u=>(await as(u,'select bl_load(null) x'))[0].x;A.equal((await load(o2)).members.length,0);A.equal((await load(o2)).loans.length,0);A.equal((await load(o1)).loans.length,2);A.equal((await load(out)).me,null);
  await no(as(null,'select bl_load(null)'),/permission denied/);await no(as(o1,'update bl_loans set paid=0'),/permission denied/);await no(as(o1,'select bl__credit($1,9)',[m]),/permission denied/);await no(as(o1,`select bl_make_admin('o1@x.co','x')`),/permission denied/);
  await no(go(out,'member',{}),/not active/);await no(go(o1,'staff',{id:s1,role:'admin'}),/permission/);await no(go(o2,'repay',{op_id:U(),loan_id:l,amount:5}),/portfolio/);A.equal((await as(out,'select * from bl_members')).length,0);A.equal((await as(o1,'select * from bl_audit')).length,0);
  await go(adm,'staff',{id:s1,role:'loan_officer',status:'inactive'});await no(go(o1,'repay',{op_id:U(),loan_id:l,amount:5}),/not active/);
  const bal=await Q(`select m.savings_balance-coalesce(sum(s.amount) filter(where s.status='approved'),0) d from bl_members m left join bl_savings s on s.member_id=m.id group by m.id`),lb=await Q(`select l.paid-coalesce(sum(r.applied) filter(where r.status='approved'),0) d,l.paid_interest-coalesce(sum(r.interest) filter(where r.status='approved'),0) i from bl_loans l left join bl_repayments r on r.loan_id=l.id group by l.id`);
  A(bal.every(b=>+b.d===0)&&lb.every(b=>+b.d===0&&+b.i===0));console.log('✓ staff see only their portfolio, outsiders see nothing, all balances reconcile to the ledger');process.exit();
})().catch(e=>{console.error(e);process.exit(1);});
