"use strict";
// Pure validation module; no database writes.
export function buildProjectRegistration(input){
 const code=String(input.code||"").trim().toUpperCase();
 const name=String(input.name||"").trim();
 const version=String(input.version||"V01").trim().toUpperCase();
 if(!/^P[0-9]{2,8}$/.test(code))throw Error("P 編號格式錯誤");
 if(!name||name.length>200)throw Error("請輸入有效作品名稱");
 if(!/^V[0-9]+(?:\.[0-9]+)*$/.test(version))throw Error("版本格式錯誤");
 const url=new URL(input.url);
 if(url.protocol!=="https:"||url.username||url.password)throw Error("作品網址必須為 HTTPS");
 const key=code+"_"+version;
 return {project_code:code,project_name:name,short_description:String(input.description||"").trim(),version_key:key,version_code:version,version_label:String(input.label||version).trim(),version_note:String(input.note||"").trim(),target_url:url.href,counter_key:key};
}
