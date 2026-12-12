begin;
-- Operator-only registration RPC. No browser role receives execute or table grants.
create function public."P101_RegisterProject"(p_code text,p_name text,p_description text,p_version text,p_label text,p_note text,p_url text)
returns text language plpgsql security invoker set search_path='' as $reg$
declare k text;
begin
 if p_code is null or p_code !~ '^P[0-9]{2,8}$' or p_version is null or p_version !~ '^V[0-9]+([.][0-9]+)*$' or p_name is null or length(trim(p_name)) not between 1 and 200 or p_url is null or p_url !~ '^https://[^[:space:]/@]+(/[^[:space:]]*)?$' then raise exception 'Invalid registration'; end if;
 k:=p_code||'_'||p_version;
 insert into public."P101_Projects"(project_code,project_name,short_description) values(p_code,trim(p_name),coalesce(p_description,''));
 insert into public."P101_ProjectVersions"(version_key,project_code,version_code,version_label,version_note,target_url,counter_key,is_latest) values(k,p_code,p_version,coalesce(nullif(trim(p_label),''),p_version),p_note,p_url,k,true);
 insert into public."P101_ViewCounters"(counter_key,project_code,version_key,target_type,title,target_url) values(k,p_code,k,'version',trim(p_name),p_url);
 return k;
end $reg$;
revoke all on function public."P101_RegisterProject"(text,text,text,text,text,text,text) from public,anon,authenticated;
grant execute on function public."P101_RegisterProject"(text,text,text,text,text,text,text) to service_role;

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

set local role service_role;
select public."P101_RegisterProject"('P98765432','QA','','V01',null,null,'https://example.com/');
update public."P101_ViewCounters" set view_count=42 where counter_key='P98765432_V01';
select public."P101_AddProjectVersion"('P98765432','V02',null,null,'https://example.com/v2');
select public."P101_EditProject"('P98765432','QA edited','new',false);
do $qa$ begin
if not exists(select 1 from public."P101_ViewCounters" where counter_key='P98765432_V01' and view_count=42) then raise exception 'Old count changed'; end if;
if not exists(select 1 from public."P101_ViewCounters" where counter_key='P98765432_V02' and view_count=0) then raise exception 'New count wrong'; end if;
if (select count(*) from public."P101_ProjectVersions" where project_code='P98765432' and is_latest)<>1 then raise exception 'Latest count wrong'; end if;
begin perform public."P101_AddProjectVersion"('P98765432','V02',null,null,'https://example.com/'); raise exception 'Duplicate accepted'; exception when unique_violation then null; end;
if not exists(select 1 from public."P101_ProjectVersions" where version_key='P98765432_V02' and is_latest) then raise exception 'Duplicate damaged latest'; end if;
if not exists(select 1 from public."P101_Projects" where project_code='P98765432' and not is_active and project_name='QA edited') then raise exception 'Edit failed'; end if;
if has_function_privilege('authenticated','public."P101_EditProject"(text,text,text,boolean)','execute') or has_function_privilege('anon','public."P101_AddProjectVersion"(text,text,text,text,text)','execute') then raise exception 'Permission leak'; end if;
end $qa$;
reset role;
rollback;
select not exists(select 1 from public."P101_Projects" where project_code='P98765432') as rollback_verified;