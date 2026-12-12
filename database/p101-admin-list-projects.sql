create function public."P101_AdminListProjects"() returns table(project_code text,project_name text,short_description text,is_active boolean) language sql stable security invoker set search_path='' as $p101$
select p.project_code,p.project_name,p.short_description,p.is_active from public."P101_Projects" p order by p.project_code;
$p101$;
revoke all on function public."P101_AdminListProjects"() from public,anon,authenticated;
grant execute on function public."P101_AdminListProjects"() to service_role;
