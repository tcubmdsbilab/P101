-- Replace migration COMMIT with this test. Rollback only.
do $qa$ declare u uuid; p text; begin select id into u from auth.users limit 1; select project_code into p from public."P101_Projects" order by project_code limit 1; if u is null or p is null then raise exception 'Missing test prerequisites'; end if; insert into p101_gallery_private."TblP101GalleryManagers" values(u); perform set_config('request.jwt.claim.sub',u::text,true); perform set_config('p101.qa_project',p,true); end $qa$;
set local role authenticated;
do $qa$ declare s uuid; p uuid; begin
p:=public."P101_SaveStudentWork"(null,current_setting('p101.qa_project'),'QA extension','QA','https://example.com',null,'en',0,true);
s:=public."P101_SaveStudentWork"(null,null,'QA independent','QA','https://example.com',null,'en',0,false);
if not exists(select 1 from public."P101_AdminListStudentWorks"() where student_work_id=s and student_number=1) then raise exception 'S numbering failed'; end if;
if exists(select 1 from public."P101_ListStudentWorks"() where student_work_id=s) then raise exception 'Draft leaked'; end if;
perform public."P101_SaveStudentWork"(s,null,'QA edited','QA','https://example.com',null,'en',0,true);
if not exists(select 1 from public."P101_ListStudentWorks"() where student_work_id=s and student_code='S001' and work_name='QA edited') then raise exception 'Publish failed'; end if;
perform public."P101_SaveStudentWork"(s,null,'QA edited','QA','https://example.com',null,'en',0,false);
if exists(select 1 from public."P101_ListStudentWorks"() where student_work_id=s) then raise exception 'Withdraw failed'; end if;
end $qa$;
reset role;
set local role anon;
do $qa$ begin if (select count(*) from public."P101_ListStudentWorks"())<>1 then raise exception 'Anonymous visibility failed'; end if; end $qa$;
reset role;
rollback;
select to_regnamespace('p101_gallery_private') is null as rollback_verified;