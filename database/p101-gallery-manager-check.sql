create function public."P101_IsGalleryManager"() returns boolean language sql stable security invoker set search_path='' as $mgr$
select exists(select 1 from p101_gallery_private."TblP101GalleryManagers" where user_id=(select auth.uid()));
$mgr$;
revoke all on function public."P101_IsGalleryManager"() from public,anon,authenticated;
grant execute on function public."P101_IsGalleryManager"() to authenticated;
