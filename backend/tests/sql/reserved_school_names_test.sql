-- No school takes an address Askolar needs, and existing schools are not disturbed.
\set ON_ERROR_STOP on
-- act as the server, which may change an address (people may not: schools_guard), so this check is what refuses
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
begin;
do $$
declare refused int := 0; n text;
begin
  foreach n in array array['www', 'api', 'admin', 'askolar', 'about', 'how-it-works'] loop
    begin
      insert into public.schools (slug, name) values (n, 'A school');
    exception when raise_exception then refused := refused + 1;
    end;
  end loop;
  if refused <> 6 then raise exception 'a reserved address was accepted (% of 6 refused)', refused; end if;
  insert into public.schools (slug, name) values ('api-secondary-school', 'Names that only contain a reserved word are fine');
  begin
    update public.schools set slug = 'www' where slug = 'api-secondary-school';
    raise exception 'an address was changed to a reserved one';
  exception when raise_exception then
    if sqlerrm not like 'That address is kept%' then raise; end if;
  end;
  update public.schools set name = 'Renamed' where slug = 'api-secondary-school';   -- other changes are not checked
end $$;
rollback;
select 'reserved school name tests passed';
