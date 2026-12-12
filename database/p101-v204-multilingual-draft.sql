create function public."P101_EditProjectMultilingual"(p_code text,p_source text,p_texts jsonb,p_active boolean,p_url text,p_date date) returns void language plpgsql security invoker set search_path='' as $body$
declare t jsonb; original jsonb; oldname text; olddesc text; oldlang text;
begin
if p_source is null or p_source not in ('zh-Hant','en','ja') or p_active is null or jsonb_typeof(p_texts) is distinct from 'array' then raise exception 'Invalid fields'; end if;
if jsonb_array_length(p_texts)<>3 or (select count(distinct x->>'language') from jsonb_array_elements(p_texts) x where x->>'language' in ('zh-Hant','en','ja'))<>3 then raise exception 'Invalid languages'; end if;
for t in select * from jsonb_array_elements(p_texts) loop
if jsonb_typeof(t->'project_name') is distinct from 'string' or jsonb_typeof(t->'short_description') is distinct from 'string' or coalesce(t->>'status','') not in ('draft','published','withdrawn') or length(trim(t->>'project_name'))>200 or length(t->>'short_description')>4000 or (trim(t->>'project_name')='' and trim(t->>'short_description')<>'') then raise exception 'Invalid text'; end if;
if t->>'language'=p_source then original:=t; end if;
end loop;
if trim(original->>'project_name')='' then raise exception 'Original name required'; end if;
select project_name,short_description into strict oldname,olddesc from public."P101_Projects" where project_code=p_code for update;
select original_language into oldlang from p101_gallery_private."TblP101ProjectLanguages" where project_code=p_code;
perform public."P101_SetProjectLanguage"(p_code,p_source);
perform public."P101_EditProject"(p_code,trim(original->>'project_name'),original->>'short_description',p_active);
perform public."P101_AdminUpdateWorkMetadata"(p_code,null,p_url,p_date);
for t in select * from jsonb_array_elements(p_texts) loop
if t->>'language'=p_source then continue; end if;
if trim(t->>'project_name')='' then
update p101_gallery_private."TblP101ProjectTexts" set status='withdrawn' where project_code=p_code and language=t->>'language';
else
perform public."P101_SaveProjectText"(p_code,t->>'language',trim(t->>'project_name'),t->>'short_description',t->>'status');
end if;
end loop;
end $body$;
revoke all on function public."P101_EditProjectMultilingual"(text,text,jsonb,boolean,text,date) from public,anon,authenticated;
grant execute on function public."P101_EditProjectMultilingual"(text,text,jsonb,boolean,text,date) to service_role;