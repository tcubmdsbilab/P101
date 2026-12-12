-- Additive project localization; legacy original language remains unknown.
create table p101_gallery_private."TblP101ProjectTexts"(
 project_code text not null references public."P101_Projects"(project_code),
 language text not null check(language in ('zh-Hant','en','ja')),
 project_name text not null check(length(trim(project_name)) between 1 and 200),
 short_description text not null default '',
 source_name text not null, source_description text not null,
 status text not null default 'draft' check(status in ('draft','published','withdrawn','stale')),
 primary key(project_code,language)
);
alter table p101_gallery_private."TblP101ProjectTexts" enable row level security;
revoke all on p101_gallery_private."TblP101ProjectTexts" from public,anon,authenticated;
grant select on p101_gallery_private."TblP101ProjectTexts" to anon,authenticated;
grant select,insert,update on p101_gallery_private."TblP101ProjectTexts" to service_role;
create policy project_text_public on p101_gallery_private."TblP101ProjectTexts" for select to anon,authenticated using(status='published');
create table p101_gallery_private."TblP101ProjectLanguages"(
 project_code text primary key references public."P101_Projects"(project_code),
 original_language text not null check(original_language in ('zh-Hant','en','ja'))
);
alter table p101_gallery_private."TblP101ProjectLanguages" enable row level security;
revoke all on p101_gallery_private."TblP101ProjectLanguages" from public,anon,authenticated;
grant select,insert,update on p101_gallery_private."TblP101ProjectLanguages" to service_role;
-- Keep all project localization private until a filtered server-side read is implemented.
revoke select on p101_gallery_private."TblP101ProjectTexts" from anon,authenticated;
drop policy project_text_public on p101_gallery_private."TblP101ProjectTexts";
create function public."P101_SaveProjectText"(p_code text,p_language text,p_name text,p_description text,p_status text)
returns void language plpgsql security invoker set search_path='' as $txt$
declare p record; lang text;
begin
 select project_name,short_description into strict p from public."P101_Projects" where project_code=p_code for update;
 select original_language into strict lang from p101_gallery_private."TblP101ProjectLanguages" where project_code=p_code;
 if p_language=lang or p_status not in ('draft','published','withdrawn') then raise exception 'Invalid translation'; end if;
 insert into p101_gallery_private."TblP101ProjectTexts"(project_code,language,project_name,short_description,source_name,source_description,status)
 values(p_code,p_language,p_name,coalesce(p_description,''),p.project_name,p.short_description,p_status)
 on conflict(project_code,language) do update set project_name=excluded.project_name,short_description=excluded.short_description,source_name=excluded.source_name,source_description=excluded.source_description,status=excluded.status;
end $txt$;
revoke all on function public."P101_SaveProjectText"(text,text,text,text,text) from public,anon,authenticated;
grant execute on function public."P101_SaveProjectText"(text,text,text,text,text) to service_role;
create function p101_gallery_private."P101_StaleProjectTexts"() returns trigger language plpgsql security invoker set search_path='' as $stale$
begin
 if old.project_name is distinct from new.project_name or old.short_description is distinct from new.short_description then
 update p101_gallery_private."TblP101ProjectTexts" set status='stale' where project_code=new.project_code and status in ('published','draft');
 end if;
 return new;
end $stale$;
revoke all on function p101_gallery_private."P101_StaleProjectTexts"() from public,anon,authenticated;
create trigger p101_stale_project_texts after update of project_name,short_description on public."P101_Projects" for each row execute function p101_gallery_private."P101_StaleProjectTexts"();
