-- A new notice carries the Ethiopian date whatever clock the server or the session is on. Everything is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;

begin;
-- one of these two zones is on another day than Ethiopia at any hour
set local time zone 'Pacific/Kiritimati';
insert into news (title, body) values ('nd-ahead', 'x');
set local time zone 'Etc/GMT+12';
insert into news (title, body) values ('nd-behind', 'x');
select pg_temp.yes(count(*) = 2, 'a notice is dated by Ethiopia''s day, not the session''s')
  from news where title in ('nd-ahead', 'nd-behind') and date = (now() at time zone 'Africa/Addis_Ababa')::date;
rollback;
select 'notice date tests passed';
