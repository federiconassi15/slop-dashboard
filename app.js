"use strict";
const $=id=>document.getElementById(id),cfg=window.SLOP_CONFIG||{},fmt=n=>Number(n||0).toLocaleString();
let session=null,timer=null,generation=0,busy=false,refreshing=null;
const url=String(cfg.url||"").replace(/\/$/,""),key=String(cfg.publishableKey||"");
const configured=/^https:\/\/[a-z0-9-]+\.supabase\.co$/.test(url)&&!!key;
async function api(path,body,token,method="POST"){
 const headers={apikey:key,"Content-Type":"application/json"};if(token)headers.Authorization="Bearer "+token;
 const r=await fetch(url+path,{method,headers,body:body===undefined?undefined:JSON.stringify(body),cache:"no-store",signal:AbortSignal.timeout(15000)});
 if(!r.ok){const e=new Error("Request failed");e.status=r.status;throw e;}
 if(r.status===204)return null;const text=await r.text();return text?JSON.parse(text):null;
}
function clear(){generation++;session=null;clearInterval(timer);timer=null;$("dash").hidden=true;$("logout").hidden=true;$("login").hidden=false;$("games").replaceChildren();$("chart").replaceChildren();for(const k of ["robux","online","today","servers"])$(k).textContent="—";}
function setSession(s){if(!s?.access_token||!s?.refresh_token)throw new Error("Invalid session");session={access:s.access_token,refresh:s.refresh_token,expires:Date.now()+Math.max(30,Number(s.expires_in||3600))*1000};}
async function access(){
 if(!session)throw new Error("No session");
 if(Date.now()+60000<session.expires)return session.access;
 if(!refreshing){const gen=generation;refreshing=api("/auth/v1/token?grant_type=refresh_token",{refresh_token:session.refresh}).then(s=>{if(gen!==generation)throw new Error("Session ended");setSession(s);return session.access;}).finally(()=>{refreshing=null;});}
 return refreshing;
}
function render(data){
 const games=Array.isArray(data?.games)?data.games:[],daily=Array.isArray(data?.daily)?data.daily:[];
 for(const k of ["robux","online","today","servers"])$(k).textContent=fmt(games.reduce((s,x)=>s+Number(x[k]||0),0));
 $("games").replaceChildren();for(const x of games){
  const row=document.createElement("article");row.className="gameRow";
  const left=document.createElement("div"),name=document.createElement("h3"),meta=document.createElement("p"),rev=document.createElement("strong");
  name.textContent=x.name;meta.textContent=(x.enabled?"Enabled":"Disabled")+" · "+fmt(x.online)+" online · "+fmt(x.servers)+" servers · "+fmt(x.sales)+" product sales"+(x.last_seen?" · last seen "+new Date(x.last_seen).toLocaleString():" · no telemetry yet");
  rev.textContent=fmt(x.robux)+" R$";left.append(name,meta);row.append(left,rev);$("games").append(row);
 }
 if(!games.length)$("games").textContent="No games connected yet.";
 const max=Math.max(1,...daily.map(x=>Number(x.robux)||0));$("chart").replaceChildren();
 for(const x of daily){const bar=document.createElement("div");bar.className="bar";const value=document.createElement("b"),m=document.createElement("meter"),label=document.createElement("small");value.textContent=fmt(x.robux);m.min=0;m.max=max;m.value=Number(x.robux)||0;m.title=x.day+": "+fmt(x.robux)+" R$";m.setAttribute("aria-label",m.title);label.textContent=String(x.day).slice(5);bar.append(value,m,label);$("chart").append(bar);}
 $("status").textContent="Updated "+new Date(data.as_of||Date.now()).toLocaleTimeString()+" · Estimated live players / gross reported purchases";
}
async function refresh(){
 if(!session||busy)return;busy=true;const gen=generation;
 try{const token=await access();const data=await api("/rest/v1/rpc/studio_stats",{},token);if(gen!==generation)return;render(data);}
 catch(e){if(gen!==generation)return;if([401,403].includes(e.status)||!session){clear();$("loginStatus").textContent="Access denied or session expired.";}else{$("status").textContent="Unable to refresh · previous data may be stale.";} }
 finally{busy=false;}
}
$("form").addEventListener("submit",async e=>{
 e.preventDefault();if(!configured)return;$("enter").disabled=true;$("loginStatus").textContent="Signing in…";
 try{const s=await api("/auth/v1/token?grant_type=password",{email:$("email").value,password:$("password").value});$("password").value="";
  clear();setSession(s);const gen=generation;const data=await api("/rest/v1/rpc/studio_stats",{},session.access);if(gen!==generation)return;render(data);
  $("login").hidden=true;$("dash").hidden=false;$("logout").hidden=false;timer=setInterval(refresh,30000);
 }catch{clear();$("loginStatus").textContent="Login failed or staff access not granted.";}finally{$("password").value="";$("enter").disabled=false;}
});
$("logout").onclick=async()=>{const token=session?.access;clear();$("loginStatus").textContent="Signed out.";if(token)try{await api("/auth/v1/logout?scope=local",undefined,token);}catch{}};
$("refresh").onclick=refresh;
if(!configured){$("loginStatus").textContent="Backend not configured. Follow SETUP.md in the repository.";$("enter").disabled=true;}
