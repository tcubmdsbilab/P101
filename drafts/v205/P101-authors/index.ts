import { createClient } from "npm:@supabase/supabase-js@2.49.4";
const origin="https://tcubmdsbilab.github.io";
const cors={"Access-Control-Allow-Origin":origin,"Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Vary":"Origin"};
const reply=(status:number,body:unknown)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json","Cache-Control":"no-store"}});
Deno.serve(async(req)=>{
 if(req.headers.get("origin")!==origin)return reply(403,{error:"Origin denied"});
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:cors});
 if(req.method!=="POST")return reply(405,{error:"Method denied"});
 try{
 const client=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{persistSession:false,autoRefreshToken:false}});
 const r=await client.rpc("P101_ListAuthors");return r.error?reply(503,{error:"Authors unavailable"}):reply(200,r.data);
 }catch{return reply(500,{error:"Internal error"});}
});