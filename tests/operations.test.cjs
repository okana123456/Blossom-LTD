// Destructive test: run only on an empty local Postgres. Branches, edit, delete, savings to loan, member exit, duplicates.
const {Pool}=require('pg'),A=require('assert'),{randomUUID:U}=require('crypto');
const pool=new Pool({connectionString:process.env.TEST_DATABASE_URL}),Q=async(s,a)=>(await pool.query(s,a)).rows,one=async(s,a)=>(await Q(s,a))[0];
async function as(uid,sql,a=[]){const c=await pool.connect();try{await c.query('begin');await c.query(`select set_config('request.jwt.claim.sub',$1,true)`,[uid==='svc'?'':uid]);await c.query('set local role '+(uid==='svc'?'service_role':'authenticated'));const r=await c.query(sql,a);await c.query('commit');return r.rows;}catch(e){await c.query('rollback');throw e;}finally{c.release();}}
const go=async(u,act,p)=>(await as(u,'select bl_do($1,$2,null) x',[act,p]))[0].x.result,no=(p,re)=>A.rejects(p,re),dup=p=>A.rejects(p,e=>e.code==='BL001');
const user=async e=>(await one('insert into auth.users(email,password) values($1,$2) returning id',[e,'pass12345'])).id;
const mem=id=>one('select *,savings_balance::float s from bl_members where id=$1',[id]),loan=id=>one('select *,paid::float pd,total_payable::float tp from bl_loans where id=$1',[id]);
async function sound(){ // every stored balance must equal its ledger
  for(const r of await Q(`select m.savings_balance-coalesce(sum(s.amount) filter(where s.status='approved'),0) d from bl_members m left join bl_savings s on s.member_id=m.id group by m.id`)) A.equal(+r.d,0);
  for(const r of await Q(`select l.paid-coalesce(sum(r.applied) filter(where r.status='approved'),0) d,l.paid_interest-coalesce(sum(r.interest) filter(where r.status='approved'),0) i,(l.status='completed')=(l.paid=l.total_payable) k from bl_loans l left join bl_repayments r on r.loan_id=l.id where l.start_date is not null and l.status<>'deleted' group by l.id`)) A(+r.d===0&&+r.i===0&&r.k,JSON.stringify(r));
  for(const r of await Q(`select bool_and(balance_after=e) k from (select balance_after,l.total_payable-sum(applied) over(partition by loan_id order by paid_on,r.created_at,r.id) e from bl_repayments r join bl_loans l on l.id=r.loan_id where r.status='approved') x`)) A(r.k!==false);
}
(async()=>{
  const adm=await user('a@x.co');await Q(`select bl_make_admin('a@x.co','Admin')`);await Q(`update bl_products set monthly_rate=5 where code='advance'`);
  const main=(await one('select id from bl_branches')).id,kisumu=(await go(adm,'branch',{name:'Kisumu'})).id;await no(go(adm,'branch',{name:'kisumu'}),/already exists/);
  const S=async(e,role,b)=>{const u=await user(e);return [u,(await go(adm,'staff',{auth_user_id:u,email:e,full_name:e,role,branch_id:b})).id];};
  const [bmK]=await S('bmk@x.co','branch_manager',kisumu),[bmAll]=await S('bma@x.co','branch_manager',''),[o1,o1s]=await S('o1@x.co','loan_officer',main),[o2,o2s]=await S('o2@x.co','loan_officer',kisumu);
  const g=async(u,n,name,b,off)=>(await go(u,'group',{group_number:n,name,branch_id:b,officer_id:off})).id;
  await no(g(adm,1,'NoBranch',''),/Select a branch/);await no(g(adm,1,'Bad',main,o2s),/same branch/);
  const gm=await g(adm,1,'Umoja',main,o1s),gk=await g(adm,1,'Umoja',kisumu,o2s);await no(g(adm,1,'Other',main),/number is already/);await no(g(adm,2,'umoja',main),/with that name/);
  const own=await g(o2,7,'Officer made','');A.equal((await one('select branch_id b from bl_groups where id=$1',[own])).b,kisumu);
  let n=0;const M=async(u,grp,x={})=>{n++;return (await go(u,'member',{full_name:'Member '+n,national_id:String(3e7+n),phone:'0712'+String(n).padStart(6,'0'),group_id:grp,next_of_kin:[{full_name:'K',phone:'0700000000'}],...x})).id;};
  const a=await M(adm,gm,{fee_method:'Cash'}),k=await M(adm,gk);
  await dup(M(adm,gm,{phone:'0712000001'}));await M(adm,gm,{phone:'0712000001',confirm:true});await no(M(adm,gm,{national_id:' 3000 0001'}),/already belongs to Member 1/);
  // approvals belong to assigned people only
  const bmKs=(await one(`select id from bl_staff where email='bmk@x.co'`)).id,duty=perms=>go(adm,'staff',{id:bmKs,role:'branch_manager',perms}),pend=await M(bmK,gk);A.equal((await mem(pend)).status,'pending');
  for(const [x,p] of [['review',{kind:'member',id:pend,approve:true}],['member_status',{id:pend,status:'active'}],['withdraw',{op_id:U(),member_id:pend,amount:1}],['exit',{member_id:pend,reason:'x'}],['review_money',{kind:'savings',ids:[],approve:true}],['loan_review',{id:U(),decision:'approved'}],['disburse',{id:U()}]]) await no(go(bmK,x,p),/permission/);
  const pg=await g(bmK,20,'Needs approval',kisumu);await go(bmK,'group',{id:pg,name:'Needs approval',status:'active'});A.equal((await one('select status s from bl_groups where id=$1',[pg])).s,'pending');await go(adm,'delete',{kind:'group',id:pg});
  await duty({approve_members:true});await go(bmK,'review',{kind:'member',id:pend,approve:true});await no(go(bmK,'review_money',{kind:'savings',ids:[],approve:true}),/permission/);await no(go(bmK,'staff',{id:bmKs,role:'branch_manager',perms:{approve_loans:true}}),/permission/);await go(adm,'delete',{kind:'member',id:pend,reason:'test'});
  await duty({approve_members:true,approve_collections:true,approve_loans:true,disburse:true});console.log('✓ only assigned people approve; nobody can assign themselves');
  // branch walls
  const see=async u=>{const x=(await as(u,'select bl_load(null) x'))[0].x;for(const k of ['groups','members']) x[k]=x[k].filter(r=>r.status!=='deleted');return x;};A.deepEqual((await see(bmK)).groups.map(x=>x.id).sort(),[gk,own].sort());A.equal((await see(bmAll)).groups.length,3);A.equal((await see(o1)).members.length,2);
  await go(adm,'expense',{category:'Rent',amount:500,branch_id:main});await go(bmK,'expense',{category:'Rent',amount:500,branch_id:main});A.equal((await see(bmK)).expenses.length,1);A.equal((await see(bmK)).expenses[0].branch_id,kisumu);A.equal((await see(adm)).expenses.length,2);
  const eMain=(await one('select id from bl_expenses where branch_id=$1',[main])).id;await no(go(bmK,'expense',{id:eMain,delete:true}),/not in your branch/);await dup(go(adm,'expense',{category:'Rent',amount:500,branch_id:main}));
  for(const [x,p] of [['withdraw',{op_id:U(),member_id:a,amount:1}],['member_status',{id:a,status:'inactive'}],['delete',{kind:'member',id:a,reason:'x'}],['offset',{member_id:a,amount:1}],['exit',{member_id:a,reason:'x'}],['regfee',{member_id:a}],['group',{id:gm,name:'x',group_number:3}]]) await no(go(bmK,x,p),/portfolio/);
  await no(go(adm,'branch',{id:kisumu,name:'Kisumu',status:'closed'}),/groups to another/);await no(go(adm,'staff',{id:o2s,role:'loan_officer',branch_id:main}),/Transfer their book/);await no(go(adm,'transfer',{from:o2s,to:o1s}),/different branch/);
  console.log('✓ branches: separate groups, staff, expenses; managers cannot touch another branch');
  // loans
  const L=async(m,amt=10000,code='jikuze',u=adm)=>{const c=(await go(u,'loan',{op_id:U(),member_id:m,product_code:code,principal:amt,months:2,frequency:'monthly'})).code;return (await one('select id from bl_loans where code=$1',[c])).id;},live=async(m,...x)=>{const l=await L(m,...x);await go(adm,'loan_review',{id:l,decision:'approved'});await go(adm,'disburse',{id:l,fee_method:'deducted',method:'Cash'});return l;};
  let l=await L(a,10000,'jikuze',o1);await no(L(a),/already has an application/);await go(o1,'loan_edit',{id:l,product_code:'jikuze',principal:12000,months:3,frequency:'monthly'});A.equal((await loan(l)).tp,13440);
  await go(adm,'loan_review',{id:l,decision:'approved'});await no(go(o1,'loan_edit',{id:l,product_code:'jikuze',principal:9000,months:3,frequency:'monthly'}),/permission/);await go(adm,'loan_edit',{id:l,product_code:'jikuze',principal:10000,months:2,frequency:'monthly'});A.equal((await loan(l)).status,'pending');
  await no(go(o1,'delete',{kind:'loan',id:l}).then(()=>go(adm,'loan_review',{id:l,decision:'approved'})),/moved on/);l=await live(a);
  await no(go(adm,'delete',{kind:'loan',id:l}),/reason/);await go(adm,'delete',{kind:'loan',id:l,reason:'wrong member'});A.equal((await one(`select count(*)::int n from bl_fees where loan_id=$1 and not voided`,[l])).n,0);l=await live(a);
  // entries: edit and delete, waiting and approved
  const rep=async(amt,x={},u=adm)=>{await go(u,'repay',{op_id:U(),loan_id:l,amount:amt,...x});return (await one(`select id from bl_repayments where loan_id=$1 order by created_at desc limit 1`,[l])).id;},sav=async(m,amt,x={},u=adm)=>{await go(u,'saving',{op_id:U(),member_id:m,amount:amt,...x});return (await one(`select id from bl_savings where member_id=$1 order by created_at desc limit 1`,[m])).id;},ok=(kind,...ids)=>go(adm,'review_money',{kind,ids,approve:true});
  let r=await rep(1000,{},o1);await dup(rep(1000));await no(go(o2,'void',{kind:'repayment',id:r}),/portfolio/);await go(o1,'edit_money',{kind:'repayment',id:r,amount:1500});await ok('repayment',r);A.equal((await loan(l)).pd,1500);await no(go(o1,'edit_money',{kind:'repayment',id:r,amount:9}),/permission/);await no(go(o1,'void',{kind:'repayment',id:r,reason:'x'}),/permission/);
  const r2=await rep(2000);await ok('repayment',r2);await go(adm,'edit_money',{kind:'repayment',id:r,amount:1200,reason:'typing error'});A.equal((await loan(l)).pd,3200);await sound();
  await go(adm,'edit_money',{kind:'repayment',id:r2,amount:20000,reason:'x'});A.equal((await loan(l)).status,'completed');A.equal((await mem(a)).s,20000-(10800-1200));await sound();await go(adm,'edit_money',{kind:'repayment',id:r2,amount:2000,reason:'x'});A.equal((await loan(l)).status,'active');A.equal((await mem(a)).s,0);await sound();
  const r3=await rep(50,{},o1);await go(o1,'void',{kind:'repayment',id:r3});await no(go(o1,'void',{kind:'repayment',id:r3}),/already removed/);await go(adm,'void',{kind:'repayment',id:r2,reason:'x'});A.equal((await loan(l)).pd,1200);
  let s=await sav(a,5000,{method:'M-Pesa',reference:'abc1'});await dup(sav(a,60,{method:'M-Pesa',reference:'ABC1'}));await dup(rep(77,{method:'M-Pesa',reference:'Abc1'}));await sav(a,5000,{confirm:true}).then(i=>go(adm,'void',{kind:'saving',id:i}));await ok('savings',s);await go(adm,'edit_money',{kind:'saving',id:s,amount:4000,reason:'x'});A.equal((await mem(a)).s,4000);await sound();
  await no(go(adm,'delete',{kind:'member',id:a,reason:'x'}),/Use Member exit/);await no(go(adm,'delete',{kind:'loan',id:l,reason:'x'}),/repayment\(s\)/);await no(go(adm,'delete',{kind:'group',id:gm}),/member\(s\)/);
  console.log('✓ edit and delete: waiting and approved entries, applications, loans; every balance still equals its ledger');
  // savings to loan
  const op=U();await go(adm,'offset',{op_id:op,member_id:a,loan_id:l,amount:1000});await go(adm,'offset',{op_id:op,member_id:a,loan_id:l,amount:1000});A.equal((await mem(a)).s,3000);A.equal((await loan(l)).pd,2200);await no(go(adm,'offset',{op_id:U(),member_id:a,loan_id:l,amount:3001}),/only KES 3,000/);await no(go(o1,'offset',{op_id:U(),member_id:a,loan_id:l,amount:1}),/permission/);
  const f=(await one(`select id from bl_repayments where method='From savings'`)).id;await no(go(adm,'edit_money',{kind:'repayment',id:f,amount:5,reason:'x'}),/cannot be edited/);await go(adm,'void',{kind:'repayment',id:f,reason:'x'});A.equal((await mem(a)).s,4000);A.equal((await loan(l)).pd,1200);await sound();
  // exit: shortfall
  const ex=(m,x)=>go(adm,'exit',{member_id:m,reason:'Relocated',...x});await no(ex(a,{savings:4000,debt:9600}),/KES 5,600.00 must be paid/);await no(ex(a,{savings:9,debt:9600,shortfall_method:'Cash'}),/figures changed/);
  const w=await sav(a,10);await no(ex(a,{savings:4000,debt:9600,shortfall_method:'Cash'}),/waiting entries/);await go(adm,'void',{kind:'saving',id:w});
  A.deepEqual(await ex(a,{savings:4000,debt:9600,shortfall_method:'M-Pesa',reference:'QQ1'}),{used:4000,shortfall:5600,refund:0});A.equal((await loan(l)).status,'completed');A.equal((await mem(a)).status,'exited');await sound();
  await no(ex(a,{savings:0,debt:0}),/has left/);await no(go(adm,'void',{kind:'repayment',id:r,reason:'x'}),/has left/);await no(M(adm,gm,{national_id:'30000001'}),/Reactivate them/);await go(adm,'member_status',{id:a,status:'active'});A.equal((await mem(a)).exited_on,null);
  // exit: refund across two loans, and with no loans
  const l1=await live(k,5000),l2=await live(k,1000,'advance');for(const v of [9000]) await ok('savings',await sav(k,v));const debt=(await loan(l1)).tp+(await loan(l2)).tp;await no(ex(k,{savings:9000,debt}),/how the refund/);A.deepEqual(await ex(k,{savings:9000,debt,refund_method:'Cash'}),{used:debt,shortfall:0,refund:9000-debt});A.equal((await mem(k)).s,0);await sound();
  const z=await M(adm,gk);A.equal((await ex(z,{savings:0,debt:0})).refund,0);
  console.log('✓ savings to loan, and member exit with shortfall, refund, two loans, or nothing owing');
  // paybill undo
  const b=await M(adm,gm),bid=(await mem(b)).national_id,pay=async(t,amt,acc)=>as('svc','select bl_paybill_receive($1)',[{trans_id:t,amount:amt,account:acc,phone:'254700000001',name:'X',time:'20261230101010'}]);
  await pay('P1',800,'REG'+bid);A.equal((await mem(b)).s,200);A.equal((await mem(b)).reg_fee_paid,true);const pb=(await one(`select id from bl_paybill where trans_id='P1'`)).id;await no(go(adm,'delete',{kind:'regfee',id:b,reason:'x'}),/Undo the match/);await go(adm,'unmatch',{id:pb,reason:'wrong'});A.equal((await mem(b)).s,0);A.equal((await mem(b)).reg_fee_paid,false);
  await no(go(bmK,'match',{id:pb,kind:'savings',target:b}),/portfolio/);await go(adm,'match',{id:pb,kind:'savings',target:b});await go(adm,'unmatch',{id:pb,reason:'again'});await go(adm,'match',{id:pb,kind:'savings',target:b});A.equal((await mem(b)).s,800);const ps=(await one(`select id from bl_savings where reference='P1' and status='approved'`)).id;await no(go(adm,'void',{kind:'saving',id:ps,reason:'x'}),/Undo the match/);await sound();
  // mistakes with no money behind them
  const c=await M(adm,gm,{fee_method:'Cash'});await go(adm,'delete',{kind:'member',id:c,reason:'typed twice'});await M(adm,gm,{national_id:(await mem(c)).national_id});const ge=await g(adm,9,'Empty',main);await go(adm,'delete',{kind:'group',id:ge});await g(adm,9,'Empty',main);
  // meetings
  const mt=x=>({op_id:U(),group_id:gm,savings:[{op_id:U(),member_id:b,amount:100}],...x});await go(o1,'meeting',mt());const again=mt();await dup(go(o1,'meeting',again));await go(o1,'meeting',{...again,confirm:true});await go(adm,'remit',{group_id:gm,matched:true});await dup(go(adm,'remit',{group_id:gm,matched:true}));const rm=(await one('select id from bl_remittances')).id;await go(adm,'delete',{kind:'remittance',id:rm});await go(adm,'remit',{group_id:gm,matched:true});
  // two people at once
  const same=await M(adm,gm),q=await Promise.allSettled([L(same),L(same)]);A.equal(q.filter(x=>x.status==='fulfilled').length,1);
  const t=await go(adm,'group',{id:own,name:'Officer made',group_number:7,branch_id:kisumu,officer_id:o2s,status:'active'});await go(adm,'group',{id:own,name:'Officer made',group_number:7,branch_id:main,officer_id:o1s,status:'active'});A((await see(o1)).groups.some(x=>x.id===own));A(!(await see(bmK)).groups.some(x=>x.id===own));
  await sound();console.log('✓ Paybill undo, mistaken records, repeated meetings, simultaneous applications, moving a group between branches');process.exit();
})().catch(e=>{console.error(e);process.exit(1);});
