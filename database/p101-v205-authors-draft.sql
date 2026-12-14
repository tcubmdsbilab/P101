create table p101_gallery_private."TblP101Authors" (
 author_id uuid primary key default gen_random_uuid(),
 name_zh text check(length(name_zh)<=120),
 name_en text check(length(name_en)<=120),
 country_code text check(country_code ~ '^[A-Z]{2}$'),
 hometown_zh text check(length(hometown_zh)<=200),
 hometown_en text check(length(hometown_en)<=200),
 hometown_ja text check(length(hometown_ja)<=200),
 school_zh text check(length(school_zh)<=200),
 school_en text check(length(school_en)<=200),
 school_ja text check(length(school_ja)<=200),
 is_public boolean not null default false,
 show_country boolean not null default false,
 show_hometown boolean not null default false,
 show_school boolean not null default false,
 check(coalesce(nullif(btrim(name_zh),''),nullif(btrim(name_en),'')) is not null)
);
create table p101_gallery_private."TblP101WorkAuthors" (
 student_work_id uuid not null references p101_gallery_private."TblP101StudentWorks"(student_work_id) on delete cascade,
 author_id uuid not null references p101_gallery_private."TblP101Authors"(author_id) on delete restrict,
 sort_order integer not null check(sort_order>=0),
 primary key(student_work_id,author_id),
 unique(student_work_id,sort_order)
);
create index on p101_gallery_private."TblP101WorkAuthors"(author_id);
alter table p101_gallery_private."TblP101Authors" enable row level security;
alter table p101_gallery_private."TblP101WorkAuthors" enable row level security;
revoke all on p101_gallery_private."TblP101Authors",p101_gallery_private."TblP101WorkAuthors" from public,anon,authenticated;
grant select,insert,update on p101_gallery_private."TblP101Authors" to service_role;
grant select,insert,delete on p101_gallery_private."TblP101WorkAuthors" to service_role;
create function public."P101_ListAuthors"() returns jsonb language sql stable security invoker set search_path='' as $body$
select coalesce(jsonb_agg(jsonb_build_object('author_id',a.author_id,'name_zh',a.name_zh,'name_en',a.name_en,'country_code',case when a.show_country then a.country_code end,'hometown',case when a.show_hometown then jsonb_build_object('zh-Hant',a.hometown_zh,'en',a.hometown_en,'ja',a.hometown_ja) end,'school',case when a.show_school then jsonb_build_object('zh-Hant',a.school_zh,'en',a.school_en,'ja',a.school_ja) end,'works',coalesce((select jsonb_agg(jsonb_build_object('student_work_id',w.student_work_id,'project_code',w.project_code,'student_number',w.student_number,'work_name',w.work_name,'sort_order',r.sort_order,'target_url',case when not w.is_unavailable then w.target_url end,'is_unavailable',w.is_unavailable)) from p101_gallery_private."TblP101WorkAuthors" r join p101_gallery_private."TblP101StudentWorks" w using(student_work_id) where r.author_id=a.author_id and w.is_active and (w.project_code is null or exists(select 1 from public."P101_Projects" p where p.project_code=w.project_code and p.is_active))),'[]'::jsonb)) order by coalesce(a.name_zh,a.name_en),a.author_id),'[]'::jsonb) from p101_gallery_private."TblP101Authors" a where a.is_public;
$body$;
revoke all on function public."P101_ListAuthors"() from public,anon,authenticated;
grant execute on function public."P101_ListAuthors"() to service_role;