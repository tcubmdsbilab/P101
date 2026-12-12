-- P101 additive migration draft. Verify schema is NOT exposed before applying.
begin;
create schema p101_gallery_private;
revoke all on schema p101_gallery_private from public;
grant usage on schema p101_gallery_private to anon, authenticated;
create table p101_gallery_private."TblP101GalleryManagers"(user_id uuid primary key references auth.users(id) on delete cascade);
create sequence p101_gallery_private.student_number_seq;
create table p101_gallery_private."TblP101StudentWorks"(
 student_work_id uuid primary key default gen_random_uuid(),
 student_number bigint unique check(student_number > 0),
 project_code text references public."P101_Projects"(project_code),
 work_name text not null check(length(trim(work_name)) between 1 and 200),
 author_name text not null check(length(trim(author_name)) between 1 and 120),
 target_url text not null check(target_url ~ '^https://[^[:space:]]+$'),
 thumbnail_url text check(thumbnail_url ~ '^https://[^[:space:]]+$'),
 original_language text not null check(original_language in ('zh-Hant','en','ja')),
 sort_order integer not null default 0,
 check ((project_code is null) = (student_number is not null)),
 is_active boolean not null default false
);
alter table p101_gallery_private."TblP101GalleryManagers" enable row level security;
alter table p101_gallery_private."TblP101StudentWorks" enable row level security;
revoke all on all tables in schema p101_gallery_private from public,anon,authenticated;
grant select on p101_gallery_private."TblP101GalleryManagers" to authenticated;
create policy manager_self on p101_gallery_private."TblP101GalleryManagers" for select to authenticated using(user_id=(select auth.uid()));
grant select on p101_gallery_private."TblP101StudentWorks" to anon,authenticated;
grant usage on sequence p101_gallery_private.student_number_seq to authenticated;
grant insert(student_number,project_code,work_name,author_name,target_url,thumbnail_url,original_language,sort_order,is_active),update(work_name,author_name,target_url,thumbnail_url,original_language,sort_order,is_active) on p101_gallery_private."TblP101StudentWorks" to authenticated;
create policy published_read on p101_gallery_private."TblP101StudentWorks" for select to anon,authenticated using(is_active);
create policy manager_read on p101_gallery_private."TblP101StudentWorks" for select to authenticated using(exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())));
create policy manager_insert on p101_gallery_private."TblP101StudentWorks" for insert to authenticated with check(exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())));
create policy manager_update on p101_gallery_private."TblP101StudentWorks" for update to authenticated using(exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid()))) with check(exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())));
create function public."P101_ListStudentWorks"() returns table(student_work_id uuid,student_code text,project_code text,work_name text,author_name text,target_url text,thumbnail_url text,original_language text,sort_order integer) language sql stable security invoker set search_path='' as $p101body$
select w.student_work_id,case when w.project_code is null then 'S'||lpad(w.student_number::text,greatest(3,length(w.student_number::text)),'0') end,w.project_code,w.work_name,w.author_name,w.target_url,w.thumbnail_url,w.original_language,w.sort_order from p101_gallery_private."TblP101StudentWorks" w where w.is_active order by w.sort_order,w.student_number;
$p101body$;
revoke all on function public."P101_ListStudentWorks"() from public,anon,authenticated;
grant execute on function public."P101_ListStudentWorks"() to anon,authenticated;
create function public."P101_SaveStudentWork"(p_id uuid,p_project text,p_name text,p_author text,p_url text,p_thumbnail text,p_language text,p_sort integer,p_active boolean) returns uuid language plpgsql security invoker set search_path='' as $p101body$
declare v_id uuid;
begin
 if not exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())) then raise exception 'Not authorized' using errcode='42501'; end if;
 if p_id is null then
 insert into p101_gallery_private."TblP101StudentWorks"(student_number,project_code,work_name,author_name,target_url,thumbnail_url,original_language,sort_order,is_active)
 values(case when p_project is null then nextval('p101_gallery_private.student_number_seq'::regclass) end,p_project,p_name,p_author,p_url,p_thumbnail,p_language,p_sort,p_active) returning student_work_id into v_id;
 else
 update p101_gallery_private."TblP101StudentWorks" set work_name=p_name,author_name=p_author,target_url=p_url,thumbnail_url=p_thumbnail,original_language=p_language,sort_order=p_sort,is_active=p_active where student_work_id=p_id and project_code is not distinct from p_project returning student_work_id into v_id;
 if v_id is null then raise exception 'Work not found or project cannot be changed'; end if;
 end if;
 return v_id;
end $p101body$;
revoke all on function public."P101_SaveStudentWork"(uuid,text,text,text,text,text,text,integer,boolean) from public,anon,authenticated;
grant execute on function public."P101_SaveStudentWork"(uuid,text,text,text,text,text,text,integer,boolean) to authenticated;
create function public."P101_AdminListStudentWorks"() returns table(student_work_id uuid,student_number bigint,project_code text,work_name text,author_name text,target_url text,thumbnail_url text,original_language text,sort_order integer,is_active boolean) language sql stable security invoker set search_path='' as $p101body$
select w.student_work_id,w.student_number,w.project_code,w.work_name,w.author_name,w.target_url,w.thumbnail_url,w.original_language,w.sort_order,w.is_active from p101_gallery_private."TblP101StudentWorks" w where exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())) order by w.sort_order,w.student_work_id;
$p101body$;
revoke all on function public."P101_AdminListStudentWorks"() from public,anon,authenticated;
grant execute on function public."P101_AdminListStudentWorks"() to authenticated;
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

set local role service_role;
do $qa$ declare c text; begin
select project_code into strict c from public."P101_Projects" where is_active limit 1;
perform public."P101_SetProjectLanguage"(c,'zh-Hant');
perform public."P101_SaveProjectText"(c,'en','QA translation','QA','draft');
if exists(select 1 from public."P101_ListProjectTexts"('en') where project_code=c and project_name='QA translation') then raise exception 'Draft leak'; end if;
perform public."P101_SaveProjectText"(c,'en','QA translation','QA','published');
if not exists(select 1 from public."P101_ListProjectTexts"('en') where project_code=c and project_name='QA translation' and display_language='en') then raise exception 'Publish failed'; end if;
perform public."P101_SetProjectLanguage"(c,'ja');
if not exists(select 1 from public."P101_ListProjectTexts"('en') where project_code=c and display_language='ja') then raise exception 'Fallback failed'; end if;
if has_function_privilege('anon','public."P101_ListProjectTexts"(text)','execute') then raise exception 'Privilege leak'; end if;
end $qa$;
reset role;
rollback;
select to_regnamespace('p101_gallery_private') is null as rollback_verified;
-- Pending: translation lifecycle, exposure and role tests; verify private composite return type through PostgREST. Do not apply to production yet.
