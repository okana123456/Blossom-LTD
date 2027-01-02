/* Empower to Blossom Ltd: core. Data lives in memory, so opening a tab never waits for the network. */
'use strict';
const $=id=>document.getElementById(id);
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const KES=n=>'KES '+Number(n||0).toLocaleString('en-KE',{maximumFractionDigits:2});
const dayFmt=new Intl.DateTimeFormat('en-GB',{day:'2-digit',month:'short',year:'numeric',timeZone:'Africa/Nairobi'});
const isoFmt=new Intl.DateTimeFormat('en-CA',{year:'numeric',month:'2-digit',day:'2-digit',timeZone:'Africa/Nairobi'});
const fmtDate=d=>d?dayFmt.format(new Date(String(d).length===10?d+'T12:00:00+03:00':d)):'—';
const isoDay=d=>isoFmt.format(new Date(d)), today=()=>isoDay(Date.now());
const initials=n=>String(n||'').split(/\s+/).filter(Boolean).slice(0,2).map(s=>s[0]).join('').toUpperCase()||'—';
const uid=()=>crypto.randomUUID(), sum=(a,f)=>a.reduce((t,x)=>t+Number(f(x)||0),0), clean=s=>String(s||'').toLowerCase().replace(/\s+/g,' ').trim();
const plural=(n,w)=>`${n} ${w}${n===1?'':'s'}`;
const store={get(k,d=null){try{return JSON.parse(localStorage.getItem('bl_'+k))??d}catch{return d}},set(k,v){try{localStorage.setItem('bl_'+k,JSON.stringify(v));return true}catch{return false}}};
const ic=d=>`<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`;
const ICON={dash:'<rect x="3" y="3" width="7" height="9"/><rect x="14" y="3" width="7" height="5"/><rect x="14" y="12" width="7" height="9"/><rect x="3" y="16" width="7" height="5"/>',
groups:'<path d="M17 21v-2a4 4 0 0 0-3-3.87"/><path d="M9 21v-2a4 4 0 0 1 3-3.87"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
member:'<path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/>',
meeting:'<rect x="3" y="4" width="18" height="18" rx="2"/><line x1="16" y1="2" x2="16" y2="6"/><line x1="8" y1="2" x2="8" y2="6"/><line x1="3" y1="10" x2="21" y2="10"/>',
loan:'<path d="M12 1v22M17 5H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6"/>',
calc:'<rect x="4" y="2" width="16" height="20" rx="2"/><line x1="8" y1="6" x2="16" y2="6"/><line x1="8" y1="10" x2="10" y2="10"/><line x1="14" y1="10" x2="16" y2="10"/><line x1="8" y1="14" x2="10" y2="14"/><line x1="14" y1="14" x2="16" y2="14"/><line x1="8" y1="18" x2="10" y2="18"/><line x1="14" y1="18" x2="16" y2="18"/>',
order:'<path d="M9 11V6a3 3 0 0 1 6 0v5"/><rect x="4" y="11" width="16" height="10" rx="1"/>',
report:'<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><line x1="9" y1="13" x2="15" y2="13"/><line x1="9" y1="17" x2="15" y2="17"/>',
search:'<circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.65" y2="16.65"/>',
staff:'<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 11h-6M19 8v6"/>',
settings:'<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 0 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 0 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 0 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 0 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 0 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z"/>',
audit:'<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>',
rec:'<path d="M3 12h4l3-9 4 18 3-9h4"/>',
accounting:'<path d="M2 20h20M5 20V8l7-6 7 6v12"/><path d="M9 20v-5h6v5"/><path d="M9 11h6"/>',
expenses:'<rect x="2" y="5" width="20" height="14" rx="2"/><line x1="2" y1="10" x2="22" y2="10"/><path d="M7 15h2m4 0h4"/>',
savings:'<rect x="2" y="8" width="20" height="12" rx="2"/><path d="M6 8V6a4 4 0 0 1 8 0v2"/><circle cx="12" cy="14" r="2"/>',
repayments:'<path d="M12 2v20M2 12l4-4 4 4"/><path d="M22 12l-4 4-4-4"/><path d="M6 16H4a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2h-2"/>',
theme:'<path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>',
switch:'<polyline points="17 1 21 5 17 9"/><path d="M3 11V9a4 4 0 0 1 4-4h14"/><polyline points="7 23 3 19 7 15"/><path d="M21 13v2a4 4 0 0 1-4 4H3"/>'};
const icon=k=>ic(ICON[k]);
const CHECK='<path d="M9 12l2 2 4-4"/><circle cx="12" cy="12" r="10"/>',CLOCK='<path d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"/>',PHONE='<rect x="6" y="2" width="12" height="20" rx="2"/><line x1="11" y1="18" x2="13" y2="18"/>';
const ROLES={ceo:'Chief Executive Officer',admin:'Administrator',branch_manager:'Branch Manager',supervisor:'Supervisor',loan_officer:'Loan Officer'};
const PERMS={record_savings:'Record savings',record_repayments:'Record loan repayments',submit_loans:'Submit loan applications',approve_members:'Approve groups and members',approve_collections:'Approve savings and repayments',approve_loans:'Approve loans',disburse:'Disburse loans',view_reports:'View reports',manage_paybill:'Match Paybill payments'};

/* ── data ── */
const TABLES=['branches','meetings','staff','groups','members','loans','remittances','expenses','payouts','paybill','fees','savings','repayments'];
let sb=null,session=null,D=null,X=null,view='dashboard',ctx={},F={},busy=false,authMode='signin',channel=null,epoch=0;
const blank=()=>({now:null,floor:null,me:null,settings:{},products:[],...Object.fromEntries(TABLES.map(t=>[t,new Map()]))});
const COLS={savings:'id member_id group_id kind amount saved_on method reference status reason recorded_by created_at'.split(' '),repayments:'id member_id group_id loan_id amount principal interest excess balance_after paid_on method reference status reason recorded_by created_at reviewed_at'.split(' ')};
const unpack=(t,a)=>COLS[t]?(a||[]).map(r=>{const o={};COLS[t].forEach((c,i)=>{if(r[i]!==null) o[c]=r[i];});return o;}):a||[];
function merge(d){
  if(!d?.me) return false;
  if(d.full||!D) D=blank();
  // A group handed over from someone else arrives without its older records, so ask for a full reload.
  if(!d.full) for(const g of d.groups||[]) if(!D.groups.has(g.id)&&new Date(g.created_at)<new Date(D.now)-60000) D.reload=true;
  for(const t of TABLES) for(const r of unpack(t,d[t])) D[t].set(r.id,r);
  D.me=d.me; if(d.settings) D.settings=d.settings; if(d.products) D.products=d.products; D.now=d.now; if(d.full){ D.floor=d.floor; D.scope=d.scope; }
  stale(); return true;
}
const get=(t,id)=>D[t].get(id);
let memo=new Map(); const stale=()=>{X=null;memo=new Map();};
/* The branch filter lives here, once. Every tab reads through all() or ix(), so every tab follows it. */
const branchOf=(t,r)=>t==='groups'||t==='staff'||t==='expenses'?r.branch_id:get('groups',t==='payouts'?get('loans',r.loan_id)?.group_id:r.group_id)?.branch_id;
const shown=(t,r)=>{if(r.status==='deleted'||r.voided||r.deleted) return false;const at=F.branch||(sees()?'':D.me.branch_id);if(!at||t==='branches') return true;const b=branchOf(t,r);if(t==='staff'&&!b) return !['admin','ceo'].includes(r.role)&&[...D.groups.values()].some(g=>g.officer_id===r.id&&g.branch_id===at&&g.status!=='deleted');return b===at||(t==='paybill'&&!r.group_id);};
function all(t){let a=memo.get(t);if(!a) memo.set(t,a=[...D[t].values()].filter(r=>shown(t,r)));return [...a];}
const openBranches=()=>[...D.branches.values()].filter(b=>b.status==='active').sort((a,b)=>a.name.localeCompare(b.name));
const brName=id=>esc(get('branches',id)?.name||'All branches');
function setBranch(b){
  F.branch=b; store.set('branch_'+D.me.id,b); for(const k of ['memGrp','savGrp','repGrp','aprGrp','arGrp','cmpGrp','rptGrp','dashOff','lnOff','arOff','cmpOff','rptOff']) delete F[k];
  for(const k in F){ if(k.startsWith('p_')) F[k]=0; else if(/^(grp|mem|sav|rep|apl|ln|pb|cmp|st)Q$/.test(k)) delete F[k]; } stale(); if(view==='profile') view='members'; if($('br')) $('br').value=b; shellBadges(); page();
}
// Built once per data change, then shared by every tab.
function ix(){
  const t=today(); if(X&&X.day===t) return X;
  X={day:t,loansBy:new Map(),membersBy:new Map(),pos:new Map()};
  const push=(m,k,v)=>{const a=m.get(k);a?a.push(v):m.set(k,[v]);};
  for(const l of all('loans')){ push(X.loansBy,l.member_id,l); if(['active','defaulted'].includes(l.status)) X.pos.set(l.id,Rules.position(l,t)); }
  for(const m of all('members')) push(X.membersBy,m.group_id,m);
  X.open=all('loans').filter(l=>X.pos.has(l.id));
  X.loans=all('loans').sort((a,b)=>b.created_at.localeCompare(a.created_at));
  X.members=all('members').sort((a,b)=>a.full_name.localeCompare(b.full_name));
  X.groups=all('groups').sort((a,b)=>a.group_number-b.group_number);
  X.savings=all('savings').sort((a,b)=>b.saved_on.localeCompare(a.saved_on)||b.created_at.localeCompare(a.created_at));
  X.repayments=all('repayments').sort((a,b)=>b.paid_on.localeCompare(a.paid_on)||b.created_at.localeCompare(a.created_at));
  X.officers=all('staff').filter(s=>['loan_officer','supervisor','branch_manager'].includes(s.role)||X.groups.some(g=>g.officer_id===s.id)).sort((a,b)=>a.full_name.localeCompare(b.full_name));
  X.pendSav=X.savings.filter(s=>s.status==='pending'); X.pendRep=X.repayments.filter(r=>r.status==='pending');
  return X;
}
const pos=l=>ix().pos.get(l.id)||Rules.position(l,today());
const nm=(t,id)=>esc(get(t,id)?.full_name||get(t,id)?.name||'—');
const officerOf=l=>get('groups',l.group_id)?.officer_id;
const boss=()=>['admin','ceo'].includes(D.me.role), lead=()=>boss()||D.me.role==='branch_manager', sees=()=>boss()||(lead()&&!D.me.branch_id);
// Approving is assigned person by person. A branch manager approves only what an administrator ticked.
const APPROVE=['approve_members','approve_collections','approve_loans','disburse'];
const can=a=>boss()||(D.me.role==='branch_manager'?(a==='correct'?!!D.me.perms?.approve_collections:APPROVE.includes(a)?!!D.me.perms?.[a]:a!=='admin'):!!D.me.perms?.[a]);
const canView=v=>({approvals:can('approve_members')||can('approve_loans'),repayment_approvals:can('approve_collections'),savings_approvals:can('approve_collections'),paybill:can('manage_paybill'),expenses:can('manage'),accounting:can('manage'),reports:can('view_reports'),branches:boss(),staff:boss(),settings:boss(),audit:sees(),meeting:can('record_savings')||can('record_repayments')}[v]??true);

/* Device copy, encrypted. Signing out removes the key, so the copy cannot be read, but the same person's next sign-in downloads only changes. */
const idb=()=>new Promise((ok,no)=>{const r=indexedDB.open('blossom',1);r.onupgradeneeded=()=>r.result.createObjectStore('s');r.onsuccess=()=>ok(r.result);r.onerror=()=>no(r.error);});
async function disk(mode,k,v){const db=await idb();try{return await new Promise((ok,no)=>{const s=db.transaction('s',mode==='get'?'readonly':'readwrite').objectStore('s');const q=mode==='get'?s.get(k):mode==='put'?s.put(v,k):s.delete(k);q.onsuccess=()=>ok(q.result);q.onerror=()=>no(q.error);});}finally{db.close();}}
let key=null,saveT,dirty=false,saving=null;
const forgetKey=()=>{key=null;try{localStorage.removeItem('bl_key');}catch{}};
async function getKey(u){
  let k=store.get('key'); if(k?.u!==u){const {data}=await sb.rpc('bl_cache_key');if(!data) return null;k={u,k:data};store.set('key',k);}
  return key=await crypto.subtle.importKey('raw',Uint8Array.from(k.k.match(/../g),h=>parseInt(h,16)),'AES-GCM',false,['encrypt','decrypt']);
}
async function readCopy(u){try{const k=await getKey(u),b=k&&await disk('get',u);if(!b) return null;const o=JSON.parse(new TextDecoder().decode(await crypto.subtle.decrypt({name:'AES-GCM',iv:b.iv},k,b.data)));if(o.v!==2) return null;for(const t of TABLES) o[t]=new Map(o[t].map(r=>[r.id,r]));return o;}catch{return null;}}
async function saveCopy(){clearTimeout(saveT);saveT=null;if(saving) await saving;if(!dirty||!D||!key||!session) return;dirty=false;const u=session.user.id,k=key,o={...D,v:2};for(const t of TABLES) o[t]=[...D[t].values()];const raw=new TextEncoder().encode(JSON.stringify(o));
  saving=(async()=>{try{const iv=crypto.getRandomValues(new Uint8Array(12));await disk('put',u,{iv,data:await crypto.subtle.encrypt({name:'AES-GCM',iv},k,raw)});}catch{}})();await saving;saving=null;}
const saveSoon=()=>{dirty=true;saveT??=setTimeout(saveCopy,20000);};

const since=()=>D?.now?new Date(new Date(D.now).getTime()-30000).toISOString():null;
let syncing=null;
function sync({full=false,quiet=true}={}){
  if(syncing) return syncing;
  const e=epoch;
  return syncing=(async()=>{
    const {data,error}=await sb.rpc('bl_load',{p_since:full||!D?null:since()});
    if(e!==epoch) return false;
    if(error){ if(!quiet) toast('Could not refresh. '+friendly(error),'error'); banner(); return false; }
    const was=D&&{role:D.me.role,branch:D.me.branch_id}; if(!merge(data)) return 'nostaff';
    if(!data.full){ // access may have changed: drop what is no longer theirs, or reload when something was handed to them
      let again=was.role!==D.me.role||was.branch!==D.me.branch_id;
      if(!again&&!sees()&&(D.reload||data.scope!==D.scope)){
        const ids=await sb.rpc('bl_scope_ids'); if(e!==epoch||ids.error) return false;
        again=D.reload||ids.data.some(i=>!D.groups.has(i));
        if(!again){ const ok=new Set(ids.data); for(const t of ['groups','members','loans','savings','repayments','fees','remittances','meetings','paybill']) for(const [k,v] of D[t]) if(!ok.has(t==='groups'?k:v.group_id)&&(t!=='paybill'||v.group_id)) D[t].delete(k); D.scope=data.scope; stale(); }
      }
      if(again){ const r=await sb.rpc('bl_load',{p_since:null}); if(e!==epoch) return false; if(!r.error&&!merge(r.data)) return 'nostaff'; }
    }
    saveSoon(); banner(); if(!quiet) toast('Figures are up to date.','success'); return true;
  })().finally(()=>syncing=null);
}
const loadedRanges=new Set();
// Older periods are fetched once, only when someone asks for them.
function needRange(start){
  if(start>=D.floor) return true;
  if(!loadedRanges.has('busy')){ loadedRanges.add('busy'); const to=Rules.addDays(D.floor,-1),e=epoch;
    sb.rpc('bl_history',{p_member:null,p_from:start,p_to:to}).then(({data,error})=>{loadedRanges.delete('busy'); if(e!==epoch) return; if(error) return toast(friendly(error),'error');
      for(const t of ['savings','repayments','fees']) for(const r of unpack(t,data[t])) D[t].set(r.id,r); D.floor=start; saveSoon(); stale(); page();}); }
  $('page').innerHTML='<div class="card card-pad empty"><span class="spinner"></span><h4>Loading older records…</h4></div>'; return false;
}
const friendly=e=>/invalid login credentials/i.test(e?.message||'')?'Wrong email or password.':/email not confirmed/i.test(e?.message||'')?'This email is not confirmed yet. Ask your administrator to reset your password, which also confirms it.':/rate limit|only request this after/i.test(e?.message||'')?'Too many requests. Wait a few minutes, or ask your administrator to reset your password.':/already registered/i.test(e?.message||'')?'That email already has a sign-in account.':/fetch|network|load failed/i.test(e?.message||'')?'No connection. Check the internet and try again.':/invalid input syntax|violates|null value/i.test(e?.message||'')?'Some details are missing or not valid. Check the form and try again.':(e?.message||'Something went wrong.');

/* Every change goes through one database call that saves and returns only what changed. */
async function act(action,p,{ok='Saved',keep=false}={}){
  if(busy) return null; busy=true; document.querySelectorAll('.modal-foot .btn,[data-busy]').forEach(b=>b.disabled=true);
  const e=epoch; let again='';
  try{
    const {data,error}=await sb.rpc('bl_do',{p_action:action,p,p_since:since()});
    if(e!==epoch) return null;
    if(error?.code==='BL001'){ again=error.message; return null; }
    if(error){ toast(friendly(error),'error'); return null; }
    merge(data.delta); saveSoon(); if(!keep) closeModal(); if(ok) toast(ok,'success'); shellBadges(); page(); return data.result||{};
  }finally{ busy=false; document.querySelectorAll('.modal-foot .btn,[data-busy]').forEach(b=>b.disabled=false);
    if(again) over('Already recorded?',again+' Is this a separate, genuine entry?',()=>act(action,{...p,confirm:true},{ok,keep}),'Yes, record it'); }
}
// A question on top of an open form, so nothing already typed is lost.
function over(title,text,fn,label){
  const d=document.createElement('div');d.className='modal-back show over';d.innerHTML=`<div class="modal" role="alertdialog" aria-modal="true"><div class="modal-head"><h3>${esc(title)}</h3></div><div class="modal-body">${esc(text)}</div><div class="modal-foot"><button class="btn btn-outline">Go back</button><button class="btn btn-primary">${esc(label)}</button></div></div>`;
  const [no,yes]=d.querySelectorAll('.modal-foot button');no.onclick=()=>d.remove();yes.onclick=()=>{d.remove();fn();};$('modal-root').append(d);no.focus();
}

/* ── small interface pieces ── */
function toast(m,type='info'){const d=document.createElement('div');d.className='toast '+type;d.textContent=m;$('toast-stack').append(d);setTimeout(()=>d.remove(),type==='error'?7000:3500);}
function banner(){const b=$('status-banner'),off=!navigator.onLine;b.className='status-banner'+(off?' show':'');b.textContent=off?'You are offline. You can view saved records; meeting entries are kept on this device until the connection returns.':'';}
function modal(title,body,actions=[],size=''){
  $('modal-root').innerHTML=`<div class="modal-back show"><div class="modal ${size}" role="dialog" aria-modal="true" aria-label="${esc(title)}"><div class="modal-head"><h3>${esc(title)}</h3><button class="x-btn" aria-label="Close" onclick="closeModal()">×</button></div><div class="modal-body">${body}</div>${actions.length?`<div class="modal-foot">${actions.map((a,i)=>`<button class="btn ${a[2]||'btn-outline'}" data-act="${i}">${a[0]}</button>`).join('')}</div>`:''}</div></div>`;
  actions.forEach((a,i)=>$('modal-root').querySelector(`[data-act="${i}"]`).onclick=()=>a[1]());
  $('modal-root').querySelector('form')?.addEventListener('submit',e=>{e.preventDefault();actions.at(-1)?.[1]();});
  $('modal-root').querySelector('input:not([type=hidden]),select')?.focus();
}
const closeModal=()=>{$('modal-root').innerHTML='';};
document.addEventListener('keydown',e=>{if(e.key==='Escape'){closeModal();closeMenu();}});
const CANCEL=['Cancel',closeModal];
function formData(id='f'){const f=$(id);if(!f.reportValidity()) return null;return Object.fromEntries([...new FormData(f)].map(([k,v])=>[k,typeof v==='string'?v.trim():v]));}
const inp=(label,name,val='',attr='')=>`<div class="field"><label for="i-${name}">${label}</label><input id="i-${name}" name="${name}" value="${esc(val)}" ${attr}></div>`;
// Every password box has a Show button.
const pw=(label,name,auto='new-password',attr='minlength="8"',hint='At least 8 characters')=>`<div class="field"><label for="i-${name}">${label}</label><div class="pw"><input id="i-${name}" name="${name}" type="password" required ${attr} autocomplete="${auto}" autocapitalize="none" spellcheck="false" ${hint?`placeholder="${hint}"`:''}><button type="button" aria-label="Show password" aria-pressed="false" onclick="showPw(this)">Show</button></div></div>`;
function showPw(b){const i=b.previousElementSibling,on=i.type==='password';i.type=on?'text':'password';b.textContent=on?'Hide':'Show';b.setAttribute('aria-pressed',on);b.setAttribute('aria-label',on?'Hide password':'Show password');i.focus();}
const opts=(list,sel)=>list.map(o=>{const [v,l]=Array.isArray(o)?o:[o,o];return `<option value="${esc(v)}" ${String(v)===String(sel??'')?'selected':''}>${esc(l)}</option>`;}).join('');
const sel=(label,name,list,val='',attr='')=>`<div class="field"><label for="i-${name}">${label}</label><select id="i-${name}" name="${name}" ${attr}>${opts(list,val)}</select></div>`;
const askReason=(title,text,fn,cls='btn-danger')=>modal(title,`<form id="f"><p style="margin-top:0">${text}</p>${inp('Reason *','reason','','required')}</form>`,[CANCEL,[title,()=>{const d=formData();if(d) fn(d.reason);},cls]]);
const confirmBox=(title,text,fn,cls='btn-primary',label='Confirm')=>modal(title,`<p style="margin:0">${text}</p>`,[CANCEL,[label,fn,cls]]);
function menu(ev,items){
  ev.stopPropagation(); items=items.filter(Boolean);
  const r=ev.currentTarget.getBoundingClientRect(),root=$('actmenu-root');
  root.innerHTML=`<div class="act-menu show">${items.map((x,i)=>`<button data-i="${i}" class="${x[2]?'danger':''}">${x[0]}</button>`).join('')}</div>`;
  const m=root.firstChild; m.style.top=Math.max(8,Math.min(r.bottom+4,innerHeight-m.offsetHeight-10))+'px'; m.style.left=Math.max(8,Math.min(r.left,innerWidth-m.offsetWidth-10))+'px';
  m.onclick=e=>{const b=e.target.closest('button');if(b){closeMenu();items[b.dataset.i][1]();}};
}
const closeMenu=()=>{$('actmenu-root').innerHTML='';}; document.addEventListener('click',closeMenu); addEventListener('scroll',closeMenu,true);
const dots=call=>`<button class="act-btn" aria-label="Actions" onclick="${call}">···</button>`;
const badge=(t,c='grey')=>`<span class="badge b-${c}">${esc(t)}</span>`;
const ST={pending:['Pending','yellow'],approved:['Approved','green'],active:['Active','blue'],completed:['Completed','grey'],defaulted:['Defaulted','red'],rejected:['Rejected','red'],cancelled:['Cancelled','grey'],paying_out:['Paying out','yellow'],voided:['Deleted','grey'],inactive:['Inactive','grey'],exited:['Left','grey']};
const stat=s=>badge(...(ST[s]||[s]));
const kpi=(l,v,d='',c='')=>`<div class="kpi ${c&&'k-'+c}"><div class="l">${l}</div><div class="v">${v}</div><div class="d">${d}</div></div>`;
const head=(t,d,a='')=>`<div class="page-head"><div><h1>${t}</h1><div class="desc">${d}</div></div><div class="actions">${a}</div></div>`;
const empty=(t,d='')=>`<div class="empty"><h4>${t}</h4><p>${d}</p></div>`;
// cols: 'Name' or '#Name' for right-aligned numbers
function table(cols,rows,none='No records found',card=true){
  const t=`<table class="tbl"><thead><tr>${cols.map(c=>c[0]==='#'?`<th class="num">${c.slice(1)}</th>`:`<th>${c}</th>`).join('')}</tr></thead><tbody>${rows.map(r=>`<tr ${r.attr||''}>${r.map((c,i)=>`<td${cols[i][0]==='#'?' class="num"':''}>${c}</td>`).join('')}</tr>`).join('')||`<tr><td colspan="${cols.length}">${empty(none)}</td></tr>`}</tbody></table>`;
  return card?`<div class="table-wrap">${t}</div>`:`<div style="overflow-x:auto">${t}</div>`;
}
function paged(key,list,size=25){
  const n=Math.max(1,Math.ceil(list.length/size)),p=Math.min(F['p_'+key]||0,n-1);
  return {rows:list.slice(p*size,p*size+size),bar:list.length>size?`<div class="pager"><span>Showing ${p*size+1}-${Math.min(list.length,p*size+size)} of ${list.length}</span><div><button class="btn btn-sm btn-outline" ${p?'':'disabled'} onclick="set('p_${key}',${p-1})">← Prev</button><span>Page ${p+1} of ${n}</span><button class="btn btn-sm btn-outline" ${p<n-1?'':'disabled'} onclick="set('p_${key}',${p+1})">Next →</button></div></div>`:''};
}
function set(k,v){F[k]=v;if(!k.startsWith('p_')) for(const q in F) if(q.startsWith('p_')) F[q]=0;page();}
const search=(k,ph)=>`<div class="search-box grow"><span class="ic">${icon('search')}</span><input id="q-${k}" aria-label="${ph}" placeholder="${ph}" value="${esc(F[k]||'')}" oninput="typed('${k}',this)"></div>`;
let typeT; function typed(k,el){F[k]=el.value;clearTimeout(typeT);typeT=setTimeout(()=>{const at=el.selectionStart;set(k,F[k]);const n=$('q-'+k);if(n){n.focus();n.setSelectionRange(at,at);}},130);}
const pickSel=(k,label,list)=>`<select aria-label="${label}" onchange="set('${k}',this.value)"><option value="">${label}</option>${opts(list,F[k])}</select>`;
const groupOpts=()=>ix().groups.map(g=>[g.id,g.name]), officerOpts=()=>ix().officers.map(o=>[o.id,o.full_name]);
const tabs=(k,list,cur)=>`<div class="tabs">${list.map(([v,l])=>`<button class="${cur===v?'active':''}" onclick="set('${k}','${v}')">${l}</button>`).join('')}</div>`;
const RANGES={today:'Today',yesterday:'Yesterday',week:'This week',month:'This month','3months':'Last 3 months',custom:'Custom'};
function range(k,def='today'){
  const t=today(),v=F[k]||def,dow=(new Date(t+'T00:00:00Z').getUTCDay()+6)%7;
  const r={today:[t,t],yesterday:[Rules.addDays(t,-1),Rules.addDays(t,-1)],week:[Rules.addDays(t,-dow),t],month:[t.slice(0,8)+'01',t],'3months':[Rules.addMonths(t,-3),t],custom:[F[k+'_a']||t,F[k+'_b']||t]}[v];
  return {v,start:r[0],end:r[1],label:RANGES[v],has:d=>!!d&&d>=r[0]&&d<=r[1]};
}
const chips=(k,r)=>`<div class="chips">${Object.entries(RANGES).map(([v,l])=>`<button class="btn btn-sm ${r.v===v?'btn-primary':'btn-outline'}" onclick="set('${k}','${v}')">${l}</button>`).join('')}${r.v==='custom'?`<input type="date" aria-label="From" value="${r.start}" max="${today()}" onchange="this.value&&set('${k}_a',this.value)"><span class="muted">to</span><input type="date" aria-label="To" value="${r.end}" max="${today()}" onchange="this.value&&set('${k}_b',this.value)">`:''}</div>`;
let xl; const loadXl=()=>xl||(xl=new Promise((ok,no)=>{const s=document.createElement('script');s.src='vendor/xlsx.mini.min.js';s.onload=ok;s.onerror=()=>{xl=null;no(Error('The Excel tool could not load. Check the connection.'));};document.head.append(s);}));
async function excel(name,rows){if(!rows.length) return toast('No data to export.','warn');try{await loadXl();const wb=XLSX.utils.book_new();XLSX.utils.book_append_sheet(wb,XLSX.utils.json_to_sheet(rows),name.slice(0,31));XLSX.writeFile(wb,`${name.replace(/\W+/g,'_')}_${today()}.xlsx`);}catch(e){toast(e.message,'error');}}

/* ── sign-in ── */
const brand=()=>`<div class="auth-brand"><div class="mark">EB</div><div><h1>Empower to Blossom Ltd</h1><div class="muted" style="font-size:12px">Operational Console</div></div></div>`;
let installPrompt;
const appInstalled=()=>navigator.standalone || ['standalone','fullscreen','minimal-ui','window-controls-overlay'].some(mode=>matchMedia('(display-mode: '+mode+')').matches);
const downloadButton=()=>appInstalled()?'':'<button type="button" class="btn btn-outline btn-block" style="margin:10px 0" data-install onclick="downloadApp()">Download app</button>';
addEventListener('beforeinstallprompt',event=>{
  event.preventDefault();
  installPrompt=event;
});
addEventListener('appinstalled',()=>{
  installPrompt=null;
  document.querySelectorAll('[data-install]').forEach(button=>button.remove());
});
async function downloadApp(){
  if(installPrompt){
    const prompt=installPrompt;
    installPrompt=null;
    try{
      await prompt.prompt();
      return;
    }catch{
      // The browser can withdraw a prompt before the button is pressed.
    }
  }
  const ua=navigator.userAgent;
  const appleMobile=/iPhone|iPad|iPod/.test(ua)||(navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1);
  const instructions=appleMobile?'Open this page in Safari. Tap Share → Add to Home Screen, enable Open as Web App if shown, then tap Add.':
    /Android/.test(ua)?'Open this page in Chrome. Tap ⋮ → Add to Home screen → Install.':
    /Macintosh/.test(ua)&&/Safari/.test(ua)&&!/Chrome|Edg/.test(ua)?'In Safari, choose File → Add to Dock, then click Add.':
    'Open this page in Chrome or Edge. Click the install icon in the address bar or choose Install Blossom under Apps in Edge or Cast, save and share in Chrome.';
  modal('Download app',instructions+' If you already installed Blossom, open it from your apps.',[['Close',closeModal]]);
}
function auth(msg='',kind='error'){
  const m={signin:'Sign in to continue.',forgot:'Enter your registered email to receive a reset link. If no email arrives, ask your administrator to reset your password.',update:'Choose a new password for your account.'}[authMode];
  $('app').innerHTML=`<div class="auth-shell"><div class="auth-card">${brand()}<div class="auth-sub">${m}</div>${msg?`<div class="auth-${kind}">${esc(msg)}</div>`:''}<form id="auth">${authMode!=='update'?'<div class="field"><label for="a-e">Email address</label><input id="a-e" type="email" name="email" required autocomplete="username"></div>':''}${authMode==='signin'?pw('Password','password','current-password','',''):authMode==='update'?pw('New password','password')+pw('Type it again','again'):''}<button class="btn btn-primary btn-block">${{signin:'Sign in',forgot:'Send reset link',update:'Update password'}[authMode]}</button></form>
  ${downloadButton()}<div class="auth-sep"><span>Account assistance</span></div><button class="btn btn-outline btn-block" onclick="authMode='${authMode==='signin'?'forgot':'signin'}';auth()">${authMode==='signin'?'Forgot password':'Back to sign in'}</button>
  <div class="muted" style="text-align:center;margin-top:10px;font-size:11px">Staff do not self-register. The administrator creates accounts from Staff &amp; Permissions.</div>
  <div style="text-align:center;margin-top:14px;padding-top:12px;border-top:1px solid var(--border);font-size:10px;color:var(--text-muted)">Powered by <strong>Rudder Research and Data Analytics LTD</strong></div></div></div>`;
  $('auth').onsubmit=async e=>{
    e.preventDefault(); const f=Object.fromEntries(new FormData(e.target)),b=e.target.querySelector('.btn-primary'); b.disabled=true; b.innerHTML='<span class="spinner"></span> Please wait';
    if(authMode==='forgot'){const {error}=await sb.auth.resetPasswordForEmail(f.email.trim().toLowerCase(),{redirectTo:location.origin+'/'});return error?auth(friendly(error)):auth('If an account exists for that address, a reset link has been sent.','info');}
    if(authMode==='update'){if(f.password!==f.again) return auth('The two passwords are not the same.');const {error}=await sb.auth.updateUser({password:f.password});if(error) return auth(friendly(error));authMode='signin';history.replaceState(null,'','/');await start();return toast('Password changed.','success');}
    const {data,error}=await sb.auth.signInWithPassword({email:f.email.trim().toLowerCase(),password:f.password});
    if(error) return auth(friendly(error)); session=data.session; start();
  };
}
async function start(){
  const {data}=await sb.auth.getSession(); session=data.session; if(!session) return auth();
  const e=epoch, saved=await readCopy(session.user.id); if(e!==epoch) return;
  let shown=false;
  if(saved?.me){ D=saved; stale(); shell(); shown=true; }
  // Catch up from the device copy: only changes are downloaded. A changed portfolio triggers one full reload.
  const r=await sync({full:!shown||Date.now()-new Date(D.now)>2592e6});
  if(e!==epoch) return;
  if(r==='nostaff'){ dirty=false; await disk('del',session.user.id).catch(()=>{}); await signOut('This account is not active in the staff register. Contact your administrator.'); return; }
  if(r!==true&&!shown){ $('app').innerHTML=`<main style="min-height:100vh;display:grid;place-items:center"><div class="card card-pad"><h3>Records could not be loaded</h3><p class="muted">Check the internet connection, then retry.</p><button class="btn btn-primary" onclick="start()">Retry</button> <button class="btn btn-outline" onclick="signOut()">Sign out</button></div></main>`; return; }
  shown?softRender():shell(); live(); flushMeetings();
}
async function signOut(msg=''){await saveCopy();epoch++;if(channel) sb.removeChannel(channel);channel=null;clearTimeout(saveT);saveT=null;dirty=false;D=null;stale();F={};ctx={};view='dashboard';session=null;syncing=null;loadedRanges.clear();closeModal();forgetKey();await sb.auth.signOut();authMode='signin';auth(typeof msg==='string'?msg:'');}
let liveT,missed=false; function live(){
  if(channel) return; const ping=()=>{if(document.hidden){missed=true;return;}clearTimeout(liveT);liveT=setTimeout(async()=>{if(D&&await sync()===true) softRender();},400);};
  channel=sb.channel('blossom'); channel.on('postgres_changes',{event:'UPDATE',schema:'public',table:'bl_pulse'},m=>{if(!(D&&m.new?.at&&+new Date(m.new.at)===+new Date(D.now))) ping();}); channel.subscribe();
}
// Refresh figures without disturbing someone who is typing.
function softRender(){ if(!D||!$('page')) return; if(sees()&&openBranches().length!==($('br')?.options.length??2)-1&&!$('modal-root').firstChild) return shell(); shellBadges(); if($('page').contains(document.activeElement)&&/INPUT|SELECT|TEXTAREA/.test(document.activeElement.tagName)) return; page(); }

/* ── shell: drawn once; opening a tab only replaces the content area ── */
const NAV=[['dashboard','Dashboard',icon('dash')],['approvals','Approvals',ic(CHECK)],['groups','Groups',icon('groups')],['members','Members',icon('member')],['meeting','Meeting Recorder',icon('meeting')],['compliance','Collection Compliance',icon('report')],['savings','Savings',icon('savings')],['shares','Shares',icon('savings')],['repayments','Repayments',icon('repayments')],['repayment_approvals','Repayment Approvals',icon('repayments')],['savings_approvals','Savings Approvals',icon('savings')],['applications','Loan Applications',icon('order')],['loans','Active Loans',icon('loan')],['arrears','Due & Arrears',ic(CLOCK)],['calculator','Loan Calculator',icon('calc')],['paybill','Paybill Payments',ic(PHONE)],['reconciliation','Remittances',icon('rec')],['expenses','Expenses',icon('expenses')],['accounting','Accounting',icon('accounting')],['reports','Reports',icon('report')]];
const ADMIN=[['branches','Branches',ic('<path d="M3 21h18M5 21V5a2 2 0 0 1 2-2h6a2 2 0 0 1 2 2v16M15 9h2a2 2 0 0 1 2 2v10M8 7h4M8 11h4M8 15h4"/>')],['staff','Staff & Permissions',icon('staff')],['settings','Settings',icon('settings')],['audit','Audit Log',icon('audit')]];
const TITLES=Object.fromEntries([...NAV,...ADMIN,['profile','Member Profile']]);
function shell(){
  if(F.branch===undefined) F.branch=store.get('branch_'+D.me.id,'');
  if(F.branch&&(!sees()||get('branches',F.branch)?.status!=='active')) F.branch='';
  stale();
  const link=([k,l,i])=>`<a role="button" tabindex="0" data-v="${k}" onclick="go('${k}')" onkeydown="event.key==='Enter'&&go('${k}')"><span class="icn">${i}</span>${esc(l)}<span class="badge b-yellow" data-n="${k}" hidden></span></a>`;
  const admin=ADMIN.filter(n=>canView(n[0]));
  $('app').innerHTML=`<div class="shell"><div class="scrim" id="scrim" onclick="side(false)"></div><aside class="sidebar" id="sidebar"><div class="brand"><div class="mark">EB</div><div><div class="title">${esc(D.settings.business_name)}</div><div class="sub">Operational Console</div></div></div>
  <nav class="nav"><div class="nav-section">Operations</div>${NAV.filter(n=>canView(n[0])).map(link).join('')}${admin.length?'<div class="nav-section">Administration</div>'+admin.map(link).join(''):''}</nav>
  <div class="sidebar-footer">${downloadButton()}Paybill ${esc(D.settings.paybill_number)}<br><span style="font-size:10px;opacity:.7">Powered by Rudder Research</span></div></aside>
  <div class="main"><header class="topbar"><button class="menu-btn" aria-label="Menu" onclick="side()"><svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M3 6h18M3 12h18M3 18h18"/></svg></button><h2 id="page-title"></h2>
  <div class="user">${sees()?`<select id="br" class="branch-pick" aria-label="Branch" onchange="setBranch(this.value)"><option value="">All branches</option>${opts(openBranches().map(b=>[b.id,b.name]),F.branch)}</select>`:''}<button class="btn-ghost" title="Toggle dark mode" aria-label="Toggle dark mode" onclick="theme(true)">${icon('theme')}</button><button class="btn-ghost" title="Refresh figures" aria-label="Refresh figures" onclick="sync({quiet:false}).then(softRender)">↻</button>
  <button class="btn-ghost" title="Edit your profile" onclick="editProfile()" style="display:flex;align-items:center;gap:8px"><div style="text-align:right"><div class="name">${esc(D.me.full_name)}</div><div class="role">${ROLES[D.me.role]}${D.me.branch_id?` · ${brName(D.me.branch_id)}`:''}</div></div><div class="av">${esc(initials(D.me.full_name))}</div></button>
  <button class="btn-ghost" title="Sign out" aria-label="Sign out" onclick="signOut()"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/></svg></button></div></header><div class="content" id="page"></div>
  <nav class="bottom-nav">${[['dashboard','Home','dash'],['groups','Groups','groups'],['meeting','Meeting','meeting'],['loans','Loans','loan']].filter(n=>canView(n[0])).map(n=>`<a data-v="${n[0]}" onclick="go('${n[0]}')">${icon(n[2])}<span>${n[1]}</span></a>`).join('')}</nav></div></div>`;
  shellBadges(); page();
}
function queue(){const x=ix(),L=all('loans');return {groups:can('approve_members')?x.groups.filter(g=>g.status==='pending'):[],members:can('approve_members')?x.members.filter(m=>m.status==='pending'):[],loans:can('approve_loans')?L.filter(l=>l.status==='pending'):[],pay:can('disburse')?L.filter(l=>['approved','paying_out'].includes(l.status)):[]};}
function shellBadges(){
  if(!$('sidebar')) return; const q=queue(),n={approvals:q.groups.length+q.members.length+q.loans.length,applications:q.pay.length,repayment_approvals:ix().pendRep.length,savings_approvals:ix().pendSav.length,paybill:all('paybill').filter(p=>p.status==='unmatched').length};
  document.querySelectorAll('[data-n]').forEach(b=>{const v=n[b.dataset.n]||0;b.hidden=!v;b.textContent=v;});
}
function side(force){const s=$('sidebar'),o=force??!s.classList.contains('open');s.classList.toggle('open',o);$('scrim').classList.toggle('show',o);}
function go(v,c={}){if(!canView(v)) return toast('You do not have access to that section.','error');view=v;ctx=c;side(false);page();scrollTo(0,0);}
function page(){
  if(!D||!$('page')) return; if(!canView(view)) view='dashboard';
  $('page-title').textContent=TITLES[view]; document.querySelectorAll('[data-v]').forEach(a=>a.classList.toggle('active',a.dataset.v===view||(view==='profile'&&a.dataset.v==='members')));
  PAGES[view]();
}
function theme(flip){let d=store.get('dark',false);if(flip) store.set('dark',d=!d);document.body.classList.toggle('dark',d);}
function editProfile(){modal('Edit your profile',`<form id="f">${inp('Full name *','full_name',D.me.full_name,'required')}${inp('Phone','phone',D.me.phone,'type="tel"')}</form>`,[['Change password',myPassword],CANCEL,['Save changes',async()=>{const d=formData();if(d&&await act('profile',d)) shell();},'btn-primary']]);}
function myPassword(){modal('Change your password',`<form id="f">${pw('New password *','password')}${pw('Type it again *','again')}</form>`,[CANCEL,['Change password',async()=>{const d=formData();if(!d) return;if($('i-password').value!==$('i-again').value) return toast('The two passwords are not the same.','error');const {error}=await sb.auth.updateUser({password:$('i-password').value});if(error) return toast(friendly(error),'error');closeModal();toast('Password changed.','success');},'btn-primary']]);}

addEventListener('online',()=>{banner();if(D) sync().then(softRender).then(flushMeetings);}); addEventListener('offline',banner);
document.addEventListener('visibilitychange',()=>{if(document.hidden&&dirty) saveCopy();if(!document.hidden&&D&&(missed||Date.now()-new Date(D.now)>300000)){missed=false;sync().then(softRender);}});
addEventListener('DOMContentLoaded',()=>{
  theme(); banner(); const c=window.BLOSSOM||{};
  if(!c.url||!c.key){$('app').innerHTML=`<div class="auth-shell"><div class="auth-card">${brand()}<div class="auth-info">The database is not connected yet. Add the Supabase URL and anon key to config.js.</div></div></div>`;return;}
  const link=new URLSearchParams(location.hash.slice(1)),recovery=link.get('type')==='recovery',bad=link.get('error_description');
  sb=supabase.createClient(c.url,c.key); sb.auth.onAuthStateChange(ev=>{if(ev==='PASSWORD_RECOVERY'){authMode='update';auth();}});
  if('serviceWorker' in navigator&&isSecureContext) navigator.serviceWorker.register('/sw.js').catch(()=>{});
  // A used or expired reset link must say so, never leave a blank page.
  if(bad){history.replaceState(null,'','/');authMode='forgot';auth('That reset link has expired or was already used. Request a new one.');}
  else if(recovery) sb.auth.getSession().then(({data})=>{if(!data.session){authMode='forgot';auth('That reset link has expired or was already used. Request a new one.');}else{authMode='update';auth();}});
  else start();
});
