-- V2.0.3 student counter write API draft. Apply after metrics schema AND lifecycle schema.
begin;
create table if not exists p101_gallery_private."TblP101StudentClickLimits" (
 student_work_id uuid not null references p101_gallery_private."TblP101StudentWorks"(student_work_id),
 session_hash text not null check(length(session_hash)=64),
 last_counted_at timestamptz not null,
 primary key(student_work_id,session_hash)
);
alter table p101_gallery_private."TblP101StudentClickLimits" enable row level security;
revoke all on p101_gallery_private."TblP101StudentClickLimits" from public,anon,authenticated;
grant select,insert,update,delete on p101_gallery_private."TblP101StudentClickLimits" to service_role;
create or replace function public."P101_IncrementStudentCounter"(p_id uuid,p_session_hash text) returns bigint
language plpgsql security invoker set search_path='' as $body$
declare n bigint; accepted uuid;
begin
 if p_session_hash is null or p_session_hash !~ '^[0-9a-f]{64}$' then raise exception 'Invalid session'; end if;
 perform 1 from p101_gallery_private."TblP101StudentWorks" w
 where w.student_work_id=p_id and w.is_active and not w.is_unavailable and
 (w.project_code is null or exists(select 1 from public."P101_Projects" p where p.project_code=w.project_code and p.is_active))
 for share of w;
 if not found then raise exception 'Work unavailable'; end if;
 insert into p101_gallery_private."TblP101StudentClickLimits" as l(student_work_id,session_hash,last_counted_at)
 values(p_id,p_session_hash,clock_timestamp())
 on conflict(student_work_id,session_hash) do update set last_counted_at=excluded.last_counted_at
 where l.last_counted_at <= excluded.last_counted_at - interval '10 seconds'
 returning student_work_id into accepted;
 if accepted is not null then
 insert into p101_gallery_private."TblP101StudentCounters" as c(student_work_id,view_count) values(p_id,1)
 on conflict(student_work_id) do update set view_count=c.view_count+1 returning view_count into n;
 else
 select view_count into n from p101_gallery_private."TblP101StudentCounters" where student_work_id=p_id;
 end if;
 return coalesce(n,0);
end;
$body$;
revoke all on function public."P101_IncrementStudentCounter"(uuid,text) from public,anon,authenticated;
grant execute on function public."P101_IncrementStudentCounter"(uuid,text) to service_role;
commit;
