// Agreed lending rules, checked in the browser code. Run: node tests/rules.test.cjs
const R=require('../rules.js'),A=require('assert');
const J={name:'Jikuze',monthly_rate:4,min_amount:5000,max_amount:14999,min_months:1,max_months:12,fee_flat:200,fee_pct:0,fee_pct_from:null};
const B={name:'Biashara',monthly_rate:2.75,min_amount:15000,max_amount:null,min_months:1,max_months:null,fee_flat:0,fee_pct:2,fee_pct_from:0};
const V={name:'Advance',monthly_rate:null,min_amount:1000,max_amount:20000,min_months:1,max_months:3,fee_flat:200,fee_pct:2,fee_pct_from:15000};
A.deepEqual(R.quote(J,10000,3),{interest:1200,periods:3,total:11200,installment:3734,fee:200});
A(R.quote(J,4999,1).error);A(R.quote(J,15000,1).error);A(R.quote(J,5000,13).error);A.equal(R.quote(J,14999,12).fee,200);
A(R.quote(B,14999,1).error);A.equal(R.quote(B,15000,1).fee,300);A.equal(R.quote(B,100000,6).interest,16500);A.equal(R.quote(B,100000,6).fee,2000);
A.match(R.quote(V,5000,1).error,/interest rate/);const W={...V,monthly_rate:5};
A.equal(R.quote(W,1000,1).fee,200);A.equal(R.quote(W,14999,1).fee,200);A.equal(R.quote(W,15000,1).fee,300);A.equal(R.quote(W,20000,3).fee,400);A(R.quote(W,20001,1).error);A(R.quote(W,999,1).error);A(R.quote(W,5000,4).error);
const l={principal:10000,interest:1200,total_payable:11200,installment:3734,periods:3,frequency:'monthly',start_date:'2026-01-31',paid:0,paid_interest:0},s=R.schedule(l);
A.deepEqual(s.map(r=>r.due),['2026-02-28','2026-03-31','2026-04-30']);A.equal(s.at(-1).balance,0);A.equal(Math.round(s.reduce((t,r)=>t+r.principal,0)),10000);
A.equal(R.position(l,'2026-02-28').arrears,0);A.equal(R.position(l,'2026-02-28').cat,'duetoday');A.equal(R.position(l,'2026-03-01').arrears,3734);A.equal(R.position(l,'2026-05-01').arrears,11200);
console.log('Lending rules pass');
