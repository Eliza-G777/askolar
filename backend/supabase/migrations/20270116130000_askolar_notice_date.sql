-- A notice is dated with the day it is where the schools are. The default followed the server's clock (UTC), so a notice posted between
-- midnight and three in the morning in Ethiopia was dated the day before, and sat below notices posted earlier. Safe to run again.
alter table public.news alter column date set default ((now() at time zone 'Africa/Addis_Ababa')::date);
