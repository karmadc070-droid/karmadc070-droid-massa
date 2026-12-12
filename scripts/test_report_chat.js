// reportChat 분기 단위 시험 — index.html 에서 함수 본문을 꺼내 가짜 의존성으로 실행
const fs=require('fs'); const src=fs.readFileSync('index.html','utf8');
const i=src.indexOf('window.reportChat = async'); const j=src.indexOf('window.blockChat',i);
const body=src.slice(i,j);
async function run(as, confirmRet, status){
  const out=[]; const window={}; const T=s=>s; const confirm=()=>confirmRet; const alert=m=>out.push(['alert',m]);
  const openReport=(n,id,t)=>out.push(['report',n,id,t]); const cancelIncoming=(id,st)=>out.push(['cancel',id,st]);
  const sb={from:()=>({select:()=>({eq:()=>({single:async()=>({data:{status}})})})})};
  const CACHE={providers:[{id:'prov-1',display_name:'P'}]};
  let CHAT_AS=as, CHAT_CID='cust-1', CHAT_PID='prov-1', CHAT_BID='bk-1';
  eval(body); await window.reportChat(); return out;
}
(async()=>{
  const c=[[ 'provider',true,'accepted'],['provider',false,'accepted'],['provider',true,'completed'],['customer',true,'accepted']];
  const exp=[[['cancel','bk-1','accepted']],[['report','손님','cust-1','customer']],[['alert','이미 끝났거나 취소된 예약입니다.']],[['report','P','prov-1',undefined]]];
  let ok=true; for(let k=0;k<c.length;k++){ const r=await run(...c[k]); const pass=JSON.stringify(r)===JSON.stringify(exp[k]); ok=ok&&pass; console.log(pass?'PASS':'FAIL',c[k].join('/'),JSON.stringify(r)); }
  process.exit(ok?0:1);
})();
