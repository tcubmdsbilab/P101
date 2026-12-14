create function public."P101_AdminAuthors"() returns jsonb language sql stable security invoker set search_path='' as $b$
select jsonb_build_object('authors',coalesce((select jsonb_agg(to_jsonb(a) order by coalesce(a.name_zh,a.name_en)) from p101_gallery_private."TblP101Authors" a),'[]'::jsonb),'relationships',coalesce((select jsonb_agg(to_jsonb(r) order by r.student_work_id,r.sort_order) from p101_gallery_private."TblP101WorkAuthors" r),'[]'::jsonb));
$b$;
create function public."P101_SaveAuthor"(p_id uuid,p_data jsonb) returns uuid language plpgsql security invoker set search_path='' as $b$
declare a p101_gallery_private."TblP101Authors"%rowtype; v_id uuid;
begin
a:=jsonb_populate_record(null::p101_gallery_private."TblP101Authors",p_data);
if p_id is null then
insert into p101_gallery_private."TblP101Authors"(name_zh,name_en,country_code,hometown_zh,hometown_en,hometown_ja,school_zh,school_en,school_ja,is_public,show_country,show_hometown,show_school)
values(nullif(btrim(a.name_zh),''),nullif(btrim(a.name_en),''),nullif(upper(btrim(a.country_code)),''),a.hometown_zh,a.hometown_en,a.hometown_ja,a.school_zh,a.school_en,a.school_ja,coalesce(a.is_public,false),coalesce(a.show_country,false),coalesce(a.show_hometown,false),coalesce(a.show_school,false)) returning author_id into v_id;
else
update p101_gallery_private."TblP101Authors" set name_zh=nullif(btrim(a.name_zh),''),name_en=nullif(btrim(a.name_en),''),country_code=nullif(upper(btrim(a.country_code)),''),hometown_zh=a.hometown_zh,hometown_en=a.hometown_en,hometown_ja=a.hometown_ja,school_zh=a.school_zh,school_en=a.school_en,school_ja=a.school_ja,is_public=coalesce(a.is_public,false),show_country=coalesce(a.show_country,false),show_hometown=coalesce(a.show_hometown,false),show_school=coalesce(a.show_school,false) where author_id=p_id returning author_id into v_id;
if v_id is null then raise exception 'Author not found'; end if;
end if;
return v_id;
end $b$;
create function public."P101_SetWorkAuthors"(p_work uuid,p_authors uuid[]) returns integer language plpgsql security invoker set search_path='' as $b$
begin
if p_authors is null or cardinality(p_authors)>100 or array_position(p_authors,null) is not null then raise exception 'Invalid authors'; end if;
perform pg_advisory_xact_lock(hashtextextended(p_work::text,205));
if not exists(select 1 from p101_gallery_private."TblP101StudentWorks" where student_work_id=p_work) then raise exception 'Work not found'; end if;
delete from p101_gallery_private."TblP101WorkAuthors" where student_work_id=p_work;
insert into p101_gallery_private."TblP101WorkAuthors"(student_work_id,author_id,sort_order) select p_work,id,(ord-1)::integer from unnest(p_authors) with ordinality as t(id,ord);
return cardinality(p_authors);
end $b$;
revoke all on function public."P101_AdminAuthors"(),public."P101_SaveAuthor"(uuid,jsonb),public."P101_SetWorkAuthors"(uuid,uuid[]) from public,anon,authenticated;
grant execute on function public."P101_AdminAuthors"(),public."P101_SaveAuthor"(uuid,jsonb),public."P101_SetWorkAuthors"(uuid,uuid[]) to service_role;