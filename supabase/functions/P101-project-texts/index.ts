import {createClient} from "npm:@supabase/supabase-js@2.49.4";
const origin="https://tcubmdsbilab.github.io";
const headers={"Access-Control-Allow-Origin":origin,"Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Vary":"Origin","Content-Type":"application/json","Cache-Control":"no-store"};
const reply=(status:number,data:unknown)=>new Response(JSON.stringify(data),{status,headers});
Deno.serve(async req=>{
 if(req.headers.get("origin")!==origin)return reply(403,{error:"Origin denied"});
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
 if(req.method!=="POST")return reply(405,{error:"Method denied"});
 try{
 const raw=await req.text();if(raw.length>1024)return reply(413,{error:"Payload too large"});
 let b;try{b=JSON.parse(raw);}catch{return reply(400,{error:"Invalid JSON"});}
 if(!["zh-Hant","en","ja"].includes(b?.language))return reply(400,{error:"Invalid language"});
 const client=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{persistSession:false,autoRefreshToken:false}});
 const r=await client.rpc("P101_ListProjectTexts",{p_language:b.language});
 return r.error?reply(503,{error:"Content unavailable"}):reply(200,{projects:r.data});
 }catch{return reply(500,{error:"Internal error"});}
});