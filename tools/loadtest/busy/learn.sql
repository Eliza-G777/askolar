\set i random(1, :students)
begin;
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', md5('stu' || :i)::uuid, 'role', 'authenticated')::text, true);
select my_school_work();
select * from attempts where user_id = md5('stu' || :i)::uuid;
select * from submissions where user_id = md5('stu' || :i)::uuid;
commit;
