import { createClient } from "npm:@supabase/supabase-js@2";
Deno.serve(async (req) => {
 if(req.method!=="POST")return new Response("Method not allowed",{status:405});
 const key=req.headers.get("x-slop-key");
 if(!key||key.length>256)return new Response("Unauthorized",{status:401});
 try{
 const raw=await req.text();if(raw.length>4096)return new Response("Too large",{status:413});
 const e=JSON.parse(raw);
 const supabase=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_ANON_KEY")!);
 const {error}=await supabase.rpc("ingest",{p_game:e.game,p_key:key,p_kind:e.kind,p_job:e.job||"",p_players:e.players??0,p_receipt:e.receipt||"",p_robux:e.robux??0});
 return new Response(error?"Rejected":"OK",{status:error?403:200});
 }catch{return new Response("Invalid request",{status:400});}
});