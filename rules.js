/* Loan arithmetic. Mirrors bl_quote and bl__due in the database, which always has the final say. */
(function(root){
  const DAY=864e5, iso=d=>d.toISOString().slice(0,10), at=s=>new Date(s+'T00:00:00Z');
  const addDays=(s,n)=>iso(new Date(at(s).getTime()+n*DAY));
  function addMonths(s,n){
    const d=at(s), day=d.getUTCDate(), m=new Date(Date.UTC(d.getUTCFullYear(),d.getUTCMonth()+n,1));
    const last=new Date(Date.UTC(m.getUTCFullYear(),m.getUTCMonth()+1,0)).getUTCDate();
    m.setUTCDate(Math.min(day,last)); return iso(m);
  }
  const dueDate=(start,freq,k)=>freq==='weekly'?addDays(start,7*k):addMonths(start,k);
  // Exact half-up percentage of a whole amount, using integers so it matches Postgres numeric rounding.
  const pct=(amount,rate,times=1)=>Number((BigInt(amount)*BigInt(Math.round(rate*1e4))*BigInt(times)+500000n)/1000000n);
  const feeFor=(p,amount)=>p.fee_pct_from!=null&&amount>=Number(p.fee_pct_from)?pct(amount,Number(p.fee_pct)):Number(p.fee_flat);
  function quote(p,amount,months,freq='monthly'){
    const n=v=>Number(v).toLocaleString('en-KE'), maxM=p.max_months??60;
    if(p.monthly_rate==null) return {error:`The interest rate for ${p.name} has not been set. An administrator must enter it in Settings first.`};
    if(!Number.isInteger(amount)||amount<=0) return {error:'Enter the loan amount in whole shillings.'};
    if(amount<Number(p.min_amount)) return {error:`The minimum for ${p.name} is KES ${n(p.min_amount)}.`};
    if(p.max_amount!=null&&amount>Number(p.max_amount)) return {error:`The maximum for ${p.name} is KES ${n(p.max_amount)}.`};
    if(!Number.isInteger(months)||months<p.min_months||months>maxM) return {error:`${p.name} runs from ${p.min_months} to ${maxM} month(s).`};
    const interest=pct(amount,Number(p.monthly_rate),months), periods=months*(freq==='weekly'?4:1), total=amount+interest;
    return {interest,periods,total,installment:Math.ceil(total/periods),fee:feeFor(p,amount)};
  }
  // Works for a stored loan or for {principal,interest,total_payable,installment,periods,frequency,start_date}
  function schedule(l){
    const rows=[]; let left=Number(l.total_payable), pl=Number(l.principal), T=left;
    for(let k=1;k<=l.periods&&left>0;k++){
      const pay=k===l.periods?left:Math.min(left,Number(l.installment)), last=pay===left;
      const pr=last?pl:Math.round(pay*Number(l.principal)/T*100)/100;
      left=Math.round((left-pay)*100)/100; pl=Math.round((pl-pr)*100)/100;
      rows.push({k,due:dueDate(l.start_date,l.frequency,k),pay,principal:pr,interest:Math.round((pay-pr)*100)/100,balance:left});
    }
    return rows;
  }
  function periodsBy(l,date){ // instalments due on or before date
    if(!l.start_date||date<=l.start_date) return 0;
    let k=Math.min(l.periods,l.frequency==='weekly'?Math.floor((at(date)-at(l.start_date))/DAY/7)
      :(+date.slice(0,4)-+l.start_date.slice(0,4))*12+(+date.slice(5,7)-+l.start_date.slice(5,7)));
    while(k>0&&dueDate(l.start_date,l.frequency,k)>date) k--;
    return k;
  }
  const expectedBy=(l,date)=>{const k=periodsBy(l,date);return k>=l.periods?Number(l.total_payable):Math.min(Number(l.total_payable),k*Number(l.installment));};
  function position(l,today){
    const paid=Number(l.paid), total=Number(l.total_payable), balance=total-paid;
    const arrears=Math.max(0,expectedBy(l,addDays(today,-1))-paid), dueNow=Math.max(0,expectedBy(l,today)-paid);
    const k=Math.min(l.periods,Math.floor((paid+0.005)/Number(l.installment))+1), next=l.start_date&&balance>0?dueDate(l.start_date,l.frequency,k):null;
    const cat=balance<=0?'done':arrears>0?'arrears':next===today?'duetoday':next<=addDays(today,7)?'soon':'ontrack';
    return {paid,balance,principalLeft:Number(l.principal)-(paid-Number(l.paid_interest)),arrears,dueNow,next,cat};
  }
  const api={addDays,addMonths,dueDate,feeFor,quote,schedule,periodsBy,expectedBy,position};
  if(typeof module!=='undefined') module.exports=api; else root.Rules=api;
})(typeof window!=='undefined'?window:globalThis);
