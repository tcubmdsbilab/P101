grant update(first_published_on) on p101_gallery_private."TblP101StudentWorks" to authenticated;
create function public."P101_SaveStudentWorkV2041"(p_id uuid,p_project text,p_name text,p_author text,p_url text,p_thumbnail text,p_language text,p_sort integer,p_state text,p_reason text,p_date date) returns uuid language plpgsql security invoker set search_path='' as $body$
declare v_id uuid;
begin
if p_date>(now() at time zone 'Asia/Taipei')::date then raise exception 'Future publication date'; end if;
v_id:=public."P101_SaveStudentWorkV203"(p_id,p_project,p_name,p_author,p_url,p_thumbnail,p_language,p_sort,p_state,p_reason);
update p101_gallery_private."TblP101StudentWorks" set first_published_on=case when p_id is null and p_date is null then first_published_on else p_date end where student_work_id=v_id;
return v_id;
end $body$;
revoke all on function public."P101_SaveStudentWorkV2041"(uuid,text,text,text,text,text,text,integer,text,text,date) from public,anon,authenticated;
grant execute on function public."P101_SaveStudentWorkV2041"(uuid,text,text,text,text,text,text,integer,text,text,date) to authenticated;