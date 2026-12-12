-- V2.0.3 lifecycle draft; apply after metrics and counter drafts.
begin;
alter table p101_gallery_private."TblP101StudentWorks" add column if not exists is_unavailable boolean not null default false;
alter table p101_gallery_private."TblP101StudentWorks" add column if not exists unavailable_on date;
create table if not exists p101_gallery_private."TblP101StudentLifecycleNotes"(
 student_work_id uuid primary key references p101_gallery_private."TblP101StudentWorks"(student_work_id),
 reason text check(length(reason)<=1000)
);
alter table p101_gallery_private."TblP101StudentLifecycleNotes" enable row level security;
revoke all on p101_gallery_private."TblP101StudentLifecycleNotes" from public,anon,authenticated;
grant select,insert,update on p101_gallery_private."TblP101StudentLifecycleNotes" to service_role;
grant usage on schema p101_gallery_private to service_role;
grant select,update(is_active,is_unavailable,unavailable_on) on p101_gallery_private."TblP101StudentWorks" to service_role;
create or replace function public."P101_AdminStudentLifecycle"(p_id uuid,p_state text,p_reason text) returns void
language plpgsql security invoker set search_path='' as $body$
begin
 if p_state is null or p_state not in ('active','inactive','hidden') then raise exception 'Invalid state'; end if;
 update p101_gallery_private."TblP101StudentWorks" set is_active=p_state<>'hidden',is_unavailable=p_state='inactive',
 unavailable_on=case when p_state='inactive' then coalesce(unavailable_on,(now() at time zone 'Asia/Taipei')::date) else unavailable_on end
 where student_work_id=p_id;
 if not found then raise exception 'Unknown work'; end if;
 insert into p101_gallery_private."TblP101StudentLifecycleNotes"(student_work_id,reason) values(p_id,p_reason)
 on conflict(student_work_id) do update set reason=excluded.reason;
end;
$body$;
revoke all on function public."P101_AdminStudentLifecycle"(uuid,text,text) from public,anon,authenticated;
grant execute on function public."P101_AdminStudentLifecycle"(uuid,text,text) to service_role;
create or replace function public."P101_ListStudentLifecycle"() returns table(student_work_id uuid,is_unavailable boolean)
language sql stable security invoker set search_path='' as $body$
select w.student_work_id,w.is_unavailable from p101_gallery_private."TblP101StudentWorks" w where w.is_active;
$body$;
revoke all on function public."P101_ListStudentLifecycle"() from public,anon,authenticated;
grant execute on function public."P101_ListStudentLifecycle"() to anon,authenticated;
-- Mask unavailable links in legacy public RPC, including localized wrapper.
create or replace function public."P101_ListStudentWorks"() returns table(student_work_id uuid,student_code text,project_code text,work_name text,author_name text,target_url text,thumbnail_url text,original_language text,sort_order integer)
language sql stable security invoker set search_path='' as $body$
select w.student_work_id,case when w.project_code is null then 'S'||lpad(w.student_number::text,greatest(3,length(w.student_number::text)),'0') end,w.project_code,w.work_name,w.author_name,case when not w.is_unavailable then w.target_url end,w.thumbnail_url,w.original_language,w.sort_order from p101_gallery_private."TblP101StudentWorks" w where w.is_active order by w.sort_order,w.student_number;
$body$;
commit;
-- Before deployment: update counter RPC predicate to reject is_unavailable,
-- integrate lifecycle with atomic student save, manager read and metrics response,
-- verify no public exposure of notes and test all transitions.
