create function public."P101_AdminProjectTexts"(p_code text) returns jsonb language sql stable security invoker set search_path='' as $p$
select jsonb_build_object('original_language',(select original_language from p101_gallery_private."TblP101ProjectLanguages" where project_code=p_code),'texts',coalesce((select jsonb_agg(jsonb_build_object('language',language,'title',project_name,'description',short_description,'status',status)) from p101_gallery_private."TblP101ProjectTexts" where project_code=p_code),'[]'::jsonb));
$p$;
revoke all on function public."P101_AdminProjectTexts"(text) from public,anon,authenticated;
grant execute on function public."P101_AdminProjectTexts"(text) to service_role;
create function public."P101_AdminStudentTexts"(p_id uuid) returns jsonb language plpgsql stable security invoker set search_path='' as $p$
begin
if not exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid())) then raise exception 'Not authorized' using errcode='42501'; end if;
return jsonb_build_object('original_language',(select original_language from p101_gallery_private."TblP101StudentWorks" where student_work_id=p_id),'texts',coalesce((select jsonb_agg(jsonb_build_object('language',language,'title',work_name,'status',status)) from p101_gallery_private."TblP101StudentWorkTexts" where student_work_id=p_id),'[]'::jsonb));
end $p$;
revoke all on function public."P101_AdminStudentTexts"(uuid) from public,anon,authenticated;
grant execute on function public."P101_AdminStudentTexts"(uuid) to authenticated;
