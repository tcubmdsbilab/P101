-- V2.0.3 additive migration draft; verify before applying.
begin;
alter table public."P101_Projects" add column if not exists first_published_on date;
alter table p101_gallery_private."TblP101StudentWorks" add column if not exists first_published_on date;
-- Existing records retain unknown publication dates; only new records auto-record.
alter table public."P101_Projects" add column if not exists publication_pending boolean not null default false;
alter table p101_gallery_private."TblP101StudentWorks" add column if not exists publication_pending boolean not null default false;
alter table public."P101_Projects" alter column publication_pending set default true;
alter table p101_gallery_private."TblP101StudentWorks" alter column publication_pending set default true;
create table if not exists p101_gallery_private."TblP101StudentCounters" (
 student_work_id uuid primary key references p101_gallery_private."TblP101StudentWorks"(student_work_id),
 view_count bigint not null default 0 check(view_count>=0)
);
alter table p101_gallery_private."TblP101StudentCounters" enable row level security;
revoke all on p101_gallery_private."TblP101StudentCounters" from public,anon,authenticated;
grant select,insert,update on p101_gallery_private."TblP101StudentCounters" to service_role;
create or replace function p101_gallery_private."P101_RecordFirstPublication"() returns trigger
language plpgsql security invoker set search_path='' as $body$
begin
 if new.is_active and new.publication_pending then
  if new.first_published_on is null then new.first_published_on := (now() at time zone 'Asia/Taipei')::date; end if;
  new.publication_pending := false;
 end if;
 return new;
end;
$body$;
revoke all on function p101_gallery_private."P101_RecordFirstPublication"() from public,anon,authenticated;
drop trigger if exists p101_first_publication on public."P101_Projects";
create trigger p101_first_publication before insert or update of is_active on public."P101_Projects" for each row execute function p101_gallery_private."P101_RecordFirstPublication"();
drop trigger if exists p101_first_publication on p101_gallery_private."TblP101StudentWorks";
create trigger p101_first_publication before insert or update of is_active on p101_gallery_private."TblP101StudentWorks" for each row execute function p101_gallery_private."P101_RecordFirstPublication"();
create or replace function public."P101_ListWorkMetrics"() returns jsonb
language sql stable security invoker set search_path='' as $body$
select jsonb_build_object(
 'projects',coalesce((select jsonb_agg(jsonb_build_object('project_code',p.project_code,'first_published_on',p.first_published_on,'view_count',coalesce((select sum(c.view_count) from public."P101_ViewCounters" c join public."P101_ProjectVersions" v on v.counter_key=c.counter_key where v.project_code=p.project_code),0))) from public."P101_Projects" p where p.is_active),'[]'::jsonb),
 'students',coalesce((select jsonb_agg(jsonb_build_object('student_work_id',w.student_work_id,'first_published_on',w.first_published_on,'view_count',coalesce(c.view_count,0))) from p101_gallery_private."TblP101StudentWorks" w left join p101_gallery_private."TblP101StudentCounters" c using(student_work_id) where w.is_active and (w.project_code is null or exists(select 1 from public."P101_Projects" p where p.project_code=w.project_code and p.is_active))),'[]'::jsonb),
 'as_of',(now() at time zone 'Asia/Taipei')::date
);
$body$;
revoke all on function public."P101_ListWorkMetrics"() from public,anon,authenticated;
grant execute on function public."P101_ListWorkMetrics"() to service_role;
commit;
