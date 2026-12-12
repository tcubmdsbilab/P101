import {createClient} from "npm:@supabase/supabase-js@2.49.4";
const origin="https://tcubmdsbilab.github.io";
const headers={"Access-Control-Allow-Origin":origin,"Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Vary":"Origin","Content-Type":"application/json","Cache-Control":"no-store"};
const reply=(status:number,data:unknown)=>new Response(JSON.stringify(data),{status,headers});
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
Deno.serve(async req=>{
 if(req.headers.get("origin")!==origin)return reply(403,{error:"Origin denied"});
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
 if(req.method!=="POST")return reply(405,{error:"Method denied"});
 try{
 const reader=req.body?.getReader();if(!reader)return reply(400,{error:"Missing body"});
 const decoder=new TextDecoder();let raw="",size=0;
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.byteLength;if(size>1024){await reader.cancel();return reply(413,{error:"Payload too large"});}raw+=decoder.decode(value,{stream:true});}raw+=decoder.decode();
 let b;try{b=JSON.parse(raw);}catch{return reply(400,{error:"Invalid JSON"});}
 if(!b||typeof b!=="object"||Array.isArray(b))return reply(400,{error:"Invalid request"});
 const client=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{persistSession:false,autoRefreshToken:false}});
 if(b.action==="list"){
 const r=await client.rpc("P101_ListWorkMetrics");
 return r.error?reply(503,{error:"Metrics unavailable"}):reply(200,r.data);
 }
 if(b.action==="student-click"){
 if(typeof b.student_work_id!=="string"||!uuid.test(b.student_work_id)||typeof b.session_id!=="string"||! /^[A-Za-z0-9-]{16,100}$/.test(b.session_id))return reply(400,{error:"Invalid identifier"});
 const bytes=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(b.session_id));
 const hash=Array.from(new Uint8Array(bytes),x=>x.toString(16).padStart(2,"0")).join("");
 const r=await client.rpc("P101_IncrementStudentCounter",{p_id:b.student_work_id,p_session_hash:hash});
 return r.error?reply(503,{error:"Counter unavailable"}):reply(200,{student_work_id:b.student_work_id,view_count:r.data});
 }
 return reply(400,{error:"Invalid action"});
 }catch{return reply(500,{error:"Internal error"});}
});
