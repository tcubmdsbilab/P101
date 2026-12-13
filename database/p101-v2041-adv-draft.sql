alter table p101_gallery_private."TblP101StudentWorks" add column adv_paused_on date, add column adv_paused_days integer not null default 0 check(adv_paused_days>=0);
update p101_gallery_private."TblP101StudentWorks" set adv_paused_on=unavailable_on where is_unavailable and unavailable_on is not null;
grant update(adv_paused_on,adv_paused_days) on p101_gallery_private."TblP101StudentWorks" to authenticated;
create function p101_gallery_private."P101_TrackAdvPause"() returns trigger language plpgsql security invoker set search_path='' as $body$
declare today date:=(now() at time zone 'Asia/Taipei')::date;
begin
if tg_op='INSERT' then
 if new.is_unavailable then new.adv_paused_on:=today; end if;
elsif new.is_unavailable and not old.is_unavailable then new.adv_paused_on:=today;
elsif not new.is_unavailable and old.is_unavailable then
 new.adv_paused_days:=old.adv_paused_days+greatest(0,today-greatest(coalesce(old.adv_paused_on,today),coalesce(new.first_published_on,today)));
 new.adv_paused_on:=null;
end if;
return new;
end $body$;
revoke all on function p101_gallery_private."P101_TrackAdvPause"() from public,anon,authenticated;
create trigger p101_adv_pause before insert or update of is_unavailable on p101_gallery_private."TblP101StudentWorks" for each row execute function p101_gallery_private."P101_TrackAdvPause"();
create or replace function public."P101_ListWorkMetrics"() returns jsonb
language sql stable security invoker set search_path='' as $body$
select jsonb_build_object(
 'projects',coalesce((select jsonb_agg(jsonb_build_object('project_code',p.project_code,'first_published_on',p.first_published_on,'view_count',coalesce((select sum(c.view_count) from public."P101_ViewCounters" c join public."P101_ProjectVersions" v on v.counter_key=c.counter_key where v.project_code=p.project_code),0))) from public."P101_Projects" p where p.is_active),'[]'::jsonb),
 'students',coalesce((select jsonb_agg(jsonb_build_object('student_work_id',w.student_work_id,'first_published_on',w.first_published_on,'effective_days',case when w.first_published_on is null then null else greatest(1,coalesce(w.adv_paused_on,(now() at time zone 'Asia/Taipei')::date)-w.first_published_on+1-w.adv_paused_days) end,'view_count',coalesce(c.view_count,0))) from p101_gallery_private."TblP101StudentWorks" w left join p101_gallery_private."TblP101StudentCounters" c using(student_work_id) where w.is_active and (w.project_code is null or exists(select 1 from public."P101_Projects" p where p.project_code=w.project_code and p.is_active))),'[]'::jsonb),
 'as_of',(now() at time zone 'Asia/Taipei')::date
);
$body$;
revoke all on function public."P101_ListWorkMetrics"() from public,anon,authenticated;
grant execute on function public."P101_ListWorkMetrics"() to service_role;
