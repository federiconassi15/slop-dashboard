import { createClient } from "npm:@supabase/supabase-js@2";
const reply=(status:number,message:string)=>new Response(message,{status,headers:{"Cache-Control":"no-store","Content-Type":"text/plain; charset=utf-8"}});
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
Deno.serve(async(req)=>{
 if(req.method!=="POST")return reply(405,"Method not allowed");
 const key=req.headers.get("x-slop-key")||"";
 if(!/^[0-9a-f]{64}$/.test(key))return reply(401,"Unauthorized");
 if(Number(req.headers.get("content-length")||0)>4096)return reply(413,"Too large");
 try{
  const reader=req.body?.getReader();if(!reader)return reply(400,"Invalid request");
  const chunks:Uint8Array[]=[];let size=0;
  while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>4096){await reader.cancel();return reply(413,"Too large");}chunks.push(value);}
  const buf=new Uint8Array(size);let offset=0;for(const chunk of chunks){buf.set(chunk,offset);offset+=chunk.length;}
  const e=JSON.parse(new TextDecoder().decode(buf));
  const text=(v:unknown)=>typeof v==="string"&&v.length>=1&&v.length<=128;
  const integer=(v:unknown,max:number)=>typeof v==="number"&&Number.isInteger(v)&&v>=0&&v<=max;
  if(!e||typeof e.game!=="string"||!uuid.test(e.game))return reply(400,"Invalid game");
  if(e.kind==="heartbeat"){if(!text(e.job)||!integer(e.players,1000))return reply(400,"Invalid heartbeat");}
  else if(e.kind==="purchase"){if(!text(e.receipt)||!integer(e.robux,1000000))return reply(400,"Invalid purchase");}
  else return reply(400,"Invalid event");
  const admin=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{persistSession:false,autoRefreshToken:false}});
  const {error}=await admin.rpc("ingest",{p_game:e.game,p_key:key,p_kind:e.kind,p_job:e.kind==="heartbeat"?e.job:"",p_players:e.kind==="heartbeat"?e.players:0,p_receipt:e.kind==="purchase"?e.receipt:"",p_robux:e.kind==="purchase"?e.robux:0});
  if(error)return reply(error.code==="42501"?403:error.code==="P0001"?429:error.code==="22023"?400:503,"Rejected");
  return reply(200,"OK");
 }catch{return reply(400,"Invalid request");}
});
