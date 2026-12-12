-- Operator-only maintenance; existing browser privileges remain unchanged.
create function public."P101_EditProject"(p_code text,p_name text,p_description text,p_active boolean)
returns void language plpgsql security invoker set search_path='' as $edit$
begin
 if p_name is null or length(trim(p_name)) not between 1 and 200 or p_active is null then raise exception 'Invalid project'; end if;
 update public."P101_Projects" set project_name=trim(p_name),short_description=coalesce(p_description,''),is_active=p_active where project_code=p_code;
 if not found then raise exception 'Unknown project'; end if;
end $edit$;
create function public."P101_AddProjectVersion"(p_code text,p_version text,p_label text,p_note text,p_url text)
returns text language plpgsql security invoker set search_path='' as $ver$
declare k text; n text;
begin
 if p_version is null or p_version !~ '^V[0-9]+([.][0-9]+)*$' or p_url is null or p_url !~ '^https://[^[:space:]/@]+(/[^[:space:]]*)?$' then raise exception 'Invalid version'; end if;
 select project_name into strict n from public."P101_Projects" where project_code=p_code for update;
 k:=p_code||'_'||p_version;
 update public."P101_ProjectVersions" set is_latest=false where project_code=p_code and is_latest;
 insert into public."P101_ProjectVersions"(version_key,project_code,version_code,version_label,version_note,target_url,counter_key,is_latest) values(k,p_code,p_version,coalesce(nullif(trim(p_label),''),p_version),p_note,p_url,k,true);
 insert into public."P101_ViewCounters"(counter_key,project_code,version_key,target_type,title,target_url) values(k,p_code,k,'version',n,p_url);
 return k;
end $ver$;
revoke all on function public."P101_EditProject"(text,text,text,boolean),public."P101_AddProjectVersion"(text,text,text,text,text) from public,anon,authenticated;
grant execute on function public."P101_EditProject"(text,text,text,boolean),public."P101_AddProjectVersion"(text,text,text,text,text) to service_role;
