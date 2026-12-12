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

do $qa$ begin
perform public."P101_RegisterProject"('P98765432','QA','QA','V01',null,null,'https://example.com/');
if not exists(select 1 from public."P101_ViewCounters" where counter_key='P98765432_V01' and view_count=0) then raise exception 'counter missing'; end if;
begin perform public."P101_RegisterProject"('P98765432','Overwrite','QA','V01',null,null,'https://example.com/'); raise exception 'duplicate accepted'; exception when unique_violation then null; end;
if not exists(select 1 from public."P101_Projects" where project_code='P98765432' and project_name='QA') then raise exception 'overwrite'; end if;
end $qa$;
select has_function_privilege('anon','public."P101_RegisterProject"(text,text,text,text,text,text,text)','execute') as anon_execute,has_function_privilege('authenticated','public."P101_RegisterProject"(text,text,text,text,text,text,text)','execute') as auth_execute;
rollback;
select to_regprocedure('public."P101_RegisterProject"(text,text,text,text,text,text,text)') is null as rollback_verified;