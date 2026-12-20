-- Removes only what load_demo_tutor_and_cup.sql made (rows with its fixed ids). It does not delete any account.
-- CHANGES THE DATABASE YOU RUN IT ON. Entries people made in the sample cup are deleted with it. To try it without keeping anything, change the last word to rollback.
begin;
delete from public.competitions where id in ('dc000000-0000-4000-8000-000000000001', 'dc000000-0000-4000-8000-000000000002', 'dc000000-0000-4000-8000-000000000003', 'dc000000-0000-4000-8000-000000000004');
delete from public.courses where id = 'dc000000-0000-4000-8000-0000000000a1';
commit;
