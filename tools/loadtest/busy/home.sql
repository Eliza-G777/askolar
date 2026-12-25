\set i random(1, :students)
begin;
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', md5('stu' || :i)::uuid, 'role', 'authenticated')::text, true);
select next_up();
select my_school_work();
select count(*) from notifications where read_at is null;
commit;
