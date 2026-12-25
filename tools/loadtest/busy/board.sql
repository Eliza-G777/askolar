\set i random(1, :students)
begin;
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', md5('stu' || :i)::uuid, 'role', 'authenticated')::text, true);
select * from competition_boards(md5('cup1')::uuid);
commit;
