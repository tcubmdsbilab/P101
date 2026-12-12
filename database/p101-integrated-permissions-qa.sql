-- Run after all nine migration fragments inside a rollback-only transaction.
do $qa$ declare f text; begin
foreach f in array array['P101_AdminListProjects','P101_AdminProjectTexts','P101_SetProjectLanguage','P101_SaveProjectText','P101_RegisterProject','P101_EditProject','P101_AddProjectVersion','P101_ListProjectTexts'] loop
if not exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname=f) then raise exception 'Missing %',f; end if;
if exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname=f and (p.prosecdef or has_function_privilege('anon',p.oid,'EXECUTE') or has_function_privilege('authenticated',p.oid,'EXECUTE') or not has_function_privilege('service_role',p.oid,'EXECUTE'))) then raise exception 'Invalid permissions %',f; end if;
end loop;
if exists(select 1 from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='p101_gallery_private' and c.relkind='r' and not c.relrowsecurity) then raise exception 'RLS missing'; end if;
if has_function_privilege('anon','public."P101_AdminStudentTexts"(uuid)','execute') then raise exception 'Anonymous student admin access'; end if;
end $qa$;
set local role service_role;
do $qa$ begin perform * from public."P101_AdminListProjects"(); perform public."P101_AdminProjectTexts"('P98765432'); end $qa$;
reset role;
set local role authenticated;
do $qa$ begin
begin perform public."P101_AdminStudentTexts"(null); raise exception 'Unauthorized read succeeded'; exception when insufficient_privilege then null; end;
end $qa$;
reset role;