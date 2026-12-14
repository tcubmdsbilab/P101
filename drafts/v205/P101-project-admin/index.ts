import { createClient } from "npm:@supabase/supabase-js@2.49.4";
const origin="https://tcubmdsbilab.github.io";
const cors={"Access-Control-Allow-Origin":origin,"Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Vary":"Origin"};
const reply=(status:number,body:unknown)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json","Cache-Control":"no-store"}});
Deno.serve(async(req)=>{
 if(req.headers.get("origin")!==origin)return reply(403,{error:"Origin denied"});
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:cors});
 if(req.method!=="POST")return reply(405,{error:"Method denied"});
 try{
 const token=req.headers.get("authorization")?.match(/^Bearer (\S+)$/i)?.[1];
 if(!token)return reply(401,{error:"Login required"});
 const url=Deno.env.get("SUPABASE_URL")!, anon=Deno.env.get("SUPABASE_ANON_KEY")!;
 const user=createClient(url,anon,{global:{headers:{Authorization:"Bearer "+token}},auth:{persistSession:false,autoRefreshToken:false}});
 const identity=await user.auth.getUser(token);
 if(identity.error||!identity.data.user)return reply(401,{error:"Invalid session"});
 const check=await user.rpc("P101_IsGalleryManager");
 if(check.error||check.data!==true)return reply(403,{error:"Manager required"});
 const raw=await req.text();if(raw.length>16000)return reply(413,{error:"Payload too large"});
 let b;try{b=JSON.parse(raw);}catch{return reply(400,{error:"Invalid JSON"});}
 if(!b||typeof b!=="object"||Array.isArray(b))return reply(400,{error:"Invalid payload"});
 const action=b.action||"register";
 const admin=createClient(url,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{persistSession:false,autoRefreshToken:false}});
 const uuid=(v:unknown)=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
 if(action==="authors-admin"){
 const r=await admin.rpc("P101_AdminAuthors");return r.error?reply(503,{error:"Authors unavailable"}):reply(200,r.data);
 }
 if(action==="author-save"){
 const id=b.author_id??null,d=b.data;
 if((id!==null&&!uuid(id))||!d||typeof d!=="object"||Array.isArray(d))return reply(400,{error:"Invalid author"});
 const fields=["name_zh","name_en","country_code","hometown_zh","hometown_en","hometown_ja","school_zh","school_en","school_ja"];
 const flags=["is_public","show_country","show_hometown","show_school"];
 if(Object.keys(d).some(k=>!fields.includes(k)&&!flags.includes(k))||fields.some(k=>d[k]!=null&&(typeof d[k]!=="string"||d[k].length>200))||flags.some(k=>typeof d[k]!=="boolean")||!(d.name_zh?.trim()||d.name_en?.trim()))return reply(400,{error:"Invalid fields"});
 const r=await admin.rpc("P101_SaveAuthor",{p_id:id,p_data:d});return r.error?reply(400,{error:"Author save rejected"}):reply(200,{author_id:r.data});
 }
 if(action==="work-authors"){
 if(!uuid(b.student_work_id)||!Array.isArray(b.author_ids)||b.author_ids.length>100||!b.author_ids.every(uuid)||new Set(b.author_ids).size!==b.author_ids.length)return reply(400,{error:"Invalid relationships"});
 const r=await admin.rpc("P101_SetWorkAuthors",{p_work:b.student_work_id,p_authors:b.author_ids});return r.error?reply(400,{error:"Relationship save rejected"}):reply(200,{count:r.data});
 }
 if(action==="edit-multilingual"){
 if(typeof b.project_code!=="string"||!/^P[0-9]{2,8}$/.test(b.project_code)||!["zh-Hant","en","ja"].includes(b.original_language)||!Array.isArray(b.texts)||typeof b.is_active!=="boolean")return reply(400,{error:"Invalid fields"});
 let target;try{target=new URL(b.target_url);if(target.protocol!=="https:"||target.username||target.password)throw Error();}catch{return reply(400,{error:"Invalid URL"});}
 const date=b.first_published_on??null;if(date!==null&&(typeof date!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(date)))return reply(400,{error:"Invalid date"});
 const r=await admin.rpc("P101_EditProjectMultilingual",{p_code:b.project_code,p_source:b.original_language,p_texts:b.texts,p_active:b.is_active,p_url:target.href,p_date:date});
 return r.error?reply(400,{error:"Multilingual save rejected"}):reply(200,{ok:true});
 }
 if(action==="metadata-list"){
 const r=await admin.rpc("P101_AdminWorkMetadata");
 return r.error?reply(503,{error:"Metadata unavailable"}):reply(200,r.data);
 }
 if(action==="metadata-update"){
 const code=b.project_code??null,id=b.student_work_id??null,date=b.first_published_on??null;
 if((code===null)===(id===null))return reply(400,{error:"Select exactly one work"});
 if(code!==null&&(typeof code!=="string"||!/^P[0-9]{2,8}$/.test(code)))return reply(400,{error:"Invalid project"});
 if(id!==null&&(typeof id!=="string"||! /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)))return reply(400,{error:"Invalid student work"});
 if(date!==null&&(typeof date!=="string"||! /^\d{4}-\d{2}-\d{2}$/.test(date)))return reply(400,{error:"Invalid date"});
 let target=null;
 if(code!==null){try{const u=new URL(b.target_url);if(u.protocol!=="https:"||u.username||u.password)throw Error();target=u.href;}catch{return reply(400,{error:"Invalid URL"});}}
 const r=await admin.rpc("P101_AdminUpdateWorkMetadata",{p_code:code,p_id:id,p_url:target,p_first_published_on:date});
 return r.error?reply(400,{error:"Metadata update rejected"}):reply(200,{ok:true});
 }
 if(action==="translation-list"){
 if(typeof b.project_code!=="string")return reply(400,{error:"Invalid project"});
 const r=await admin.rpc("P101_AdminProjectTexts",{p_code:b.project_code});
 return r.error?reply(400,{error:"Read rejected"}):reply(200,r.data);
 }
 if(action==="language"){
 if(typeof b.project_code!=="string"||!["zh-Hant","en","ja"].includes(b.language))return reply(400,{error:"Invalid language"});
 const r=await admin.rpc("P101_SetProjectLanguage",{p_code:b.project_code,p_language:b.language});
 return r.error?reply(400,{error:"Language rejected"}):reply(200,{ok:true});
 }
 if(action==="translation"){
 if(["project_code","language","project_name","short_description","status"].some(k=>typeof b[k]!=="string")||!["zh-Hant","en","ja"].includes(b.language)||!["draft","published","withdrawn"].includes(b.status))return reply(400,{error:"Invalid translation"});
 const r=await admin.rpc("P101_SaveProjectText",{p_code:b.project_code,p_language:b.language,p_name:b.project_name,p_description:b.short_description,p_status:b.status});
 return r.error?reply(400,{error:"Translation rejected"}):reply(200,{ok:true});
 }
 if(action==="list"){
 const r=await admin.rpc("P101_AdminListProjects");
 if(r.error)return reply(500,{error:"List unavailable"});
 return reply(200,{projects:r.data});
 }
 if(action==="edit"){
 if(typeof b.project_code!=="string"||typeof b.project_name!=="string"||typeof b.short_description!=="string"||typeof b.is_active!=="boolean")return reply(400,{error:"Invalid fields"});
 const r=await admin.rpc("P101_EditProject",{p_code:b.project_code,p_name:b.project_name,p_description:b.short_description,p_active:b.is_active});
 return r.error?reply(400,{error:"Edit rejected"}):reply(200,{ok:true});
 }
 if(action==="version"){
 if(["project_code","version_code","version_label","version_note","target_url"].some(k=>typeof b[k]!=="string"))return reply(400,{error:"Invalid fields"});
 let t;try{t=new URL(b.target_url);}catch{return reply(400,{error:"Invalid URL"});}
 if(t.protocol!=="https:"||t.username||t.password)return reply(400,{error:"Invalid URL"});
 const r=await admin.rpc("P101_AddProjectVersion",{p_code:b.project_code,p_version:b.version_code,p_label:b.version_label,p_note:b.version_note,p_url:t.href});
 return r.error?reply(r.error.code==="23505"?409:400,{error:"Version rejected"}):reply(201,{version_key:r.data});
 }
 if(action!=="register")return reply(400,{error:"Unknown action"});
 const fields=["project_code","project_name","short_description","version_code","version_label","version_note","target_url"];
 if(fields.some(k=>typeof b[k]!=="string"))return reply(400,{error:"Invalid fields"});
 let target;try{target=new URL(b.target_url);}catch{return reply(400,{error:"Invalid URL"});}
 if(target.protocol!=="https:"||target.username||target.password)return reply(400,{error:"Invalid URL"});
 const result=await admin.rpc("P101_RegisterProject",{p_code:b.project_code,p_name:b.project_name,p_description:b.short_description,p_version:b.version_code,p_label:b.version_label,p_note:b.version_note,p_url:target.href});
 if(result.error)return reply(result.error.code==="23505"?409:400,{error:"Registration rejected"});
 return reply(201,{version_key:result.data});
 }catch{return reply(500,{error:"Internal error"});}
});
