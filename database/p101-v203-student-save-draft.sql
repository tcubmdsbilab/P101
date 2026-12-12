begin;
-- Manager-only atomic save using existing manager-checked invoker RPC.
grant update(is_unavailable,unavailable_on) on p101_gallery_private."TblP101StudentWorks" to authenticated;
grant select,insert,update on p101_gallery_private."TblP101StudentLifecycleNotes" to authenticated;
create policy lifecycle_manager on p101_gallery_private."TblP101StudentLifecycleNotes" for all to authenticated using(exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid()))) with check(exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())));
create function public."P101_SaveStudentWorkV203"(p_id uuid,p_project text,p_name text,p_author text,p_url text,p_thumbnail text,p_language text,p_sort integer,p_state text,p_reason text) returns uuid language plpgsql security invoker set search_path='' as $body$
declare v_id uuid;
begin
 if p_state is null or p_state not in ('active','inactive','hidden') then raise exception 'Invalid state'; end if;
 v_id:=public."P101_SaveStudentWork"(p_id,p_project,p_name,p_author,p_url,p_thumbnail,p_language,p_sort,p_state<>'hidden');
 update p101_gallery_private."TblP101StudentWorks" set is_unavailable=p_state='inactive',unavailable_on=case when p_state='inactive' then coalesce(unavailable_on,(now() at time zone 'Asia/Taipei')::date) else unavailable_on end where student_work_id=v_id;
 insert into p101_gallery_private."TblP101StudentLifecycleNotes"(student_work_id,reason) values(v_id,nullif(trim(p_reason),''))
 on conflict(student_work_id) do update set reason=excluded.reason;
 return v_id;
end;
$body$;
revoke all on function public."P101_SaveStudentWorkV203"(uuid,text,text,text,text,text,text,integer,text,text) from public,anon,authenticated;
grant execute on function public."P101_SaveStudentWorkV203"(uuid,text,text,text,text,text,text,integer,text,text) to authenticated;
create function public."P101_AdminStudentLifecycleList"() returns table(student_work_id uuid,state text,reason text,unavailable_on date) language sql stable security invoker set search_path='' as $body$
select w.student_work_id,case when not w.is_active then 'hidden' when w.is_unavailable then 'inactive' else 'active' end,n.reason,w.unavailable_on from p101_gallery_private."TblP101StudentWorks" w left join p101_gallery_private."TblP101StudentLifecycleNotes" n using(student_work_id) where exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid()));
$body$;
revoke all on function public."P101_AdminStudentLifecycleList"() from public,anon,authenticated;
grant execute on function public."P101_AdminStudentLifecycleList"() to authenticated;
commit;
