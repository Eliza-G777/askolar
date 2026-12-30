-- Takes Supademy's starter content out again (made by tools/starter/build.py).
-- CAREFUL: it also deletes what people did in it: their progress in these courses, test results, class work, club posts and competition entries.
-- Accounts, certificates and everything else stay. All or nothing.
begin;
delete from public.competitions where id in ('50ade300-0013-4000-8000-000000000009', '50ade300-0013-4000-8000-000000000003', '50ade300-0013-4000-8000-000000000002', '50ade300-0013-4000-8000-000000000001');
delete from public.news where id in ('50ade300-0012-4000-8000-000000000001', '50ade300-0012-4000-8000-000000000002');
delete from public.communities where id in ('50ade300-0010-4000-8000-000000000001');
delete from public.classes where id in ('50ade300-0007-4000-8000-000000000001');
delete from public.courses where id in ('50ade300-0001-4000-8000-000000000001', '50ade300-0001-4000-8000-000000000002', '50ade300-0001-4000-8000-000000000003', '50ade300-0001-4000-8000-000000000004', '50ade300-0001-4000-8000-000000000005', '50ade300-0001-4000-8000-000000000006');
delete from public.exams where id in ('50ade300-0004-4000-8000-000000000002', '50ade300-0004-4000-8000-000000000003', '50ade300-0004-4000-8000-000000000004', '50ade300-0004-4000-8000-000000000005');
commit;
