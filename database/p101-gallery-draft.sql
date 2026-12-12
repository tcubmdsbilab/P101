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
commit;
-- Pending: translation lifecycle, exposure and role tests; verify private composite return type through PostgREST. Do not apply to production yet.
