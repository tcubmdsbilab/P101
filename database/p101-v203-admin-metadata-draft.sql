-- Apply after p101-v203-metrics-draft.sql.
begin;
create or replace function public."P101_AdminUpdateWorkMetadata"(p_code text,p_id uuid,p_url text,p_first_published_on date) returns void
language plpgsql security invoker set search_path='' as $body$
declare k text;
begin
 if (p_code is null) = (p_id is null) then raise exception 'Select exactly one work'; end if;
 if p_first_published_on > (now() at time zone 'Asia/Taipei')::date then raise exception 'Future publication date'; end if;
 if p_code is not null then
  if p_url is null or p_url !~ '^https://[^/@[:space:]]+(/[^[:space:]]*)?$' then raise exception 'Invalid URL'; end if;
  perform 1 from public."P101_Projects" where project_code=p_code for update;
  if not found then raise exception 'Unknown project'; end if;
  select counter_key into strict k from public."P101_ProjectVersions" where project_code=p_code and is_latest and is_active for update;
  update public."P101_ProjectVersions" set target_url=p_url where counter_key=k;
  update public."P101_ViewCounters" set target_url=p_url where counter_key=k;
  update public."P101_Projects" set first_published_on=p_first_published_on where project_code=p_code;
 else
  update p101_gallery_private."TblP101StudentWorks" set first_published_on=p_first_published_on where student_work_id=p_id;
  if not found then raise exception 'Unknown student work'; end if;
 end if;
end;
$body$;
revoke all on function public."P101_AdminUpdateWorkMetadata"(text,uuid,text,date) from public,anon,authenticated;
grant execute on function public."P101_AdminUpdateWorkMetadata"(text,uuid,text,date) to service_role;
create or replace function public."P101_AdminWorkMetadata"() returns jsonb
language sql stable security invoker set search_path='' as $body$
select jsonb_build_object(
 'projects',coalesce((select jsonb_agg(jsonb_build_object('project_code',p.project_code,'first_published_on',p.first_published_on,'target_url',(select v.target_url from public."P101_ProjectVersions" v where v.project_code=p.project_code and v.is_latest and v.is_active limit 1))) from public."P101_Projects" p),'[]'::jsonb),
 'students',coalesce((select jsonb_agg(jsonb_build_object('student_work_id',w.student_work_id,'first_published_on',w.first_published_on)) from p101_gallery_private."TblP101StudentWorks" w),'[]'::jsonb)
);
$body$;
revoke all on function public."P101_AdminWorkMetadata"() from public,anon,authenticated;
grant execute on function public."P101_AdminWorkMetadata"() to service_role;
commit;
