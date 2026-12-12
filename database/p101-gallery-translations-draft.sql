-- Add after gallery migration, within its transaction. Draft, not production.
create table p101_gallery_private."TblP101StudentWorkTexts"(
 student_work_id uuid not null references p101_gallery_private."TblP101StudentWorks"(student_work_id) on delete cascade,
 language text not null check(language in ('zh-Hant','en','ja')),
 work_name text not null check(length(trim(work_name)) between 1 and 200),
 status text not null default 'draft' check(status in ('draft','published','withdrawn','stale')),
 source_name text not null,
 source_language text not null check(source_language in ('zh-Hant','en','ja')),
 primary key(student_work_id,language)
);
alter table p101_gallery_private."TblP101StudentWorkTexts" enable row level security;
revoke all on p101_gallery_private."TblP101StudentWorkTexts" from public,anon,authenticated;
grant select on p101_gallery_private."TblP101StudentWorkTexts" to anon,authenticated;
grant insert,update on p101_gallery_private."TblP101StudentWorkTexts" to authenticated;
create policy translation_public on p101_gallery_private."TblP101StudentWorkTexts" for select to anon,authenticated using(status='published' and exists(select 1 from p101_gallery_private."TblP101StudentWorks" w where w.student_work_id="TblP101StudentWorkTexts".student_work_id and w.is_active and w.work_name="TblP101StudentWorkTexts".source_name and w.original_language="TblP101StudentWorkTexts".source_language));
create policy translation_manager on p101_gallery_private."TblP101StudentWorkTexts" for all to authenticated using(exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid()))) with check(exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())));
create function public."P101_ListStudentWorksLocalized"(p_language text) returns table(student_work_id uuid,student_code text,project_code text,work_name text,author_name text,target_url text,thumbnail_url text,original_language text,display_language text,sort_order integer) language sql stable security invoker set search_path='' as $p101$
select w.student_work_id,w.student_code,w.project_code,coalesce(t.work_name,w.work_name),w.author_name,w.target_url,w.thumbnail_url,w.original_language,coalesce(t.language,w.original_language),w.sort_order
from public."P101_ListStudentWorks"() w left join p101_gallery_private."TblP101StudentWorkTexts" t on t.student_work_id=w.student_work_id and t.language=p_language and t.language<>w.original_language and t.status='published' and t.source_name=w.work_name and t.source_language=w.original_language
$p101$;
revoke all on function public."P101_ListStudentWorksLocalized"(text) from public,anon,authenticated;
grant execute on function public."P101_ListStudentWorksLocalized"(text) to anon,authenticated;

create function public."P101_SaveStudentWorkText"(p_id uuid,p_language text,p_name text,p_status text) returns void language plpgsql security invoker set search_path='' as $p101$
declare w record;
begin
 if not exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())) then raise exception 'Not authorized' using errcode='42501'; end if;
 select work_name,original_language into strict w from p101_gallery_private."TblP101StudentWorks" where student_work_id=p_id for update;
 if p_language=w.original_language or p_status not in ('draft','published','withdrawn') then raise exception 'Invalid translation language or status'; end if;
 insert into p101_gallery_private."TblP101StudentWorkTexts"(student_work_id,language,work_name,status,source_name,source_language) values(p_id,p_language,p_name,p_status,w.work_name,w.original_language)
 on conflict(student_work_id,language) do update set work_name=excluded.work_name,status=excluded.status,source_name=excluded.source_name,source_language=excluded.source_language;
end $p101$;
revoke all on function public."P101_SaveStudentWorkText"(uuid,text,text,text) from public,anon,authenticated;
grant execute on function public."P101_SaveStudentWorkText"(uuid,text,text,text) to authenticated;
create function p101_gallery_private."P101_StaleStudentWorkTexts"() returns trigger language plpgsql security invoker set search_path='' as $p101$
begin
 if old.work_name is distinct from new.work_name or old.original_language is distinct from new.original_language then
 update p101_gallery_private."TblP101StudentWorkTexts" set status='stale' where student_work_id=new.student_work_id and status='published';
 end if;
 return new;
end $p101$;
revoke all on function p101_gallery_private."P101_StaleStudentWorkTexts"() from public,anon,authenticated;
create trigger p101_stale_student_texts after update of work_name,original_language on p101_gallery_private."TblP101StudentWorks" for each row execute function p101_gallery_private."P101_StaleStudentWorkTexts"();
