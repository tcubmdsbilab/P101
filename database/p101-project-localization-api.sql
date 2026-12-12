grant usage on schema p101_gallery_private to service_role;
create function public."P101_SetProjectLanguage"(p_code text,p_language text)
returns void language plpgsql security invoker set search_path='' as $lang$
declare oldlang text;
begin
 if p_language is null or p_language not in ('zh-Hant','en','ja') then raise exception 'Invalid language'; end if;
 perform 1 from public."P101_Projects" where project_code=p_code for update;
 if not found then raise exception 'Unknown project'; end if;
 select original_language into oldlang from p101_gallery_private."TblP101ProjectLanguages" where project_code=p_code;
 insert into p101_gallery_private."TblP101ProjectLanguages" values(p_code,p_language) on conflict(project_code) do update set original_language=excluded.original_language;
 if oldlang is distinct from p_language then update p101_gallery_private."TblP101ProjectTexts" set status='stale' where project_code=p_code and status in ('published','draft'); end if;
end $lang$;
create function public."P101_ListProjectTexts"(p_language text)
returns table(project_code text,project_name text,short_description text,display_language text)
language sql stable security invoker set search_path='' as $list$
select p.project_code,coalesce(t.project_name,p.project_name),coalesce(t.short_description,p.short_description),coalesce(t.language,l.original_language,'und')
from public."P101_Projects" p
left join p101_gallery_private."TblP101ProjectLanguages" l on l.project_code=p.project_code
left join p101_gallery_private."TblP101ProjectTexts" t on t.project_code=p.project_code and t.language=p_language and t.language<>l.original_language and t.status='published' and t.source_name=p.project_name and t.source_description=p.short_description
where p.is_active and p_language in ('zh-Hant','en','ja');
$list$;
revoke all on function public."P101_SetProjectLanguage"(text,text),public."P101_ListProjectTexts"(text) from public,anon,authenticated;
grant execute on function public."P101_SetProjectLanguage"(text,text),public."P101_ListProjectTexts"(text) to service_role;
