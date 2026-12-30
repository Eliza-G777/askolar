-- Swahili as a fourth language: a person can keep it as theirs, and notifications come in it. Adds only; safe to run again.
begin;

alter table public.profiles drop constraint if exists profiles_lang_check;
alter table public.profiles add constraint profiles_lang_check check (lang is null or lang in ('en', 'am', 'om', 'sw'));

create or replace function public.set_my_language(p_lang text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if p_lang is null or p_lang not in ('en', 'am', 'om', 'sw') then raise exception 'Choose English (en), Amharic (am), Afaan Oromoo (om) or Swahili (sw)'; end if;
  update profiles set lang = p_lang where id = auth.uid();
end $$;
revoke execute on function public.set_my_language(text) from public, anon;
grant execute on function public.set_my_language(text) to authenticated;

alter table public.notification_templates drop constraint if exists notification_templates_lang_check;
alter table public.notification_templates add constraint notification_templates_lang_check check (lang in ('en', 'am', 'om', 'sw'));

-- the Swahili texts; a notification without one is shown in English
insert into public.notification_templates (template, lang, title, body) values
  ('assignment_marked', 'sw', 'Kazi yako imesahihishwa', '{title}'),
  ('handoff_computer', 'sw', 'Fungua hii kwenye kompyuta yako', 'Umetuma ukurasa huu kutoka kwenye simu yako. Gusa ili uufungue.'),
  ('tutor_approval', 'sw', '{child} anaomba mkufunzi', '{tutor} · {subject}. Mkufunzi haoni chochote hadi ukubali.'),
  ('tutor_approval_yes', 'sw', 'Mzazi wako amekubali', 'Ombi lako kwa {tutor} limetumwa.'),
  ('tutor_approval_no', 'sw', 'Mzazi wako amekataa', 'Ombi lako kwa {tutor} halikutumwa.'),
  ('child_marked', 'sw', '{name}: kazi imesahihishwa', '{title}'),
  ('school_notice', 'sw', 'Tangazo jipya kutoka {school}', '{title}'),
  ('session_fee_claimed', 'sw', 'Familia inasema imekulipa', '{subject} · {date}. Sema kama pesa zimefika.'),
  ('session_fee_received', 'sw', 'Malipo yako yamepokelewa', '{subject} · {date}'),
  ('session_fee_missing', 'sw', 'Mkufunzi hakupokea malipo yako', '{subject} · {date}. Angalia jinsi ulivyolipa, kisha mwambie mkufunzi.'),
  ('session_fee_tutor_paid', 'sw', 'Kipindi kimelipiwa', '{subject} · {date}'),
  ('session_fee_return_tutor', 'sw', 'Rudisha ada', '{subject} · {date} kilighairiwa baada ya malipo. Rudisha pesa, kisha weka alama kuwa zimerudishwa.'),
  ('session_fee_return_family', 'sw', 'Omba kurudishiwa ada', '{subject} · {date} kilighairiwa. Mwombe mkufunzi arudishe ada.'),
  ('deletion_asked', 'sw', 'Ombi la kufuta akaunti', '{name} ameomba akaunti yake ifutwe.'),
  ('tutor_call', 'sw', 'Familia inahitaji mkufunzi: {subject}', '{grade} Mkufunzi wa kwanza kukubali ndiye anayeipata.'),
  ('tutor_call_approval', 'sw', '{child} anaomba mkufunzi', '{subject}. Wakufunzi hawaoni chochote hadi ukubali.'),
  ('tutor_call_yes', 'sw', 'Mzazi wako amekubali', 'Wakufunzi wa {subject} sasa wanaweza kuona ombi lako.'),
  ('tutor_call_no', 'sw', 'Mzazi wako amekataa', 'Ombi lako la {subject} halikutumwa.'),
  ('tutor_call_taken', 'sw', '{tutor} amekubali', '{subject}. Sasa mnaweza kuandikiana na kukubaliana kuhusu kipindi cha kwanza.'),
  ('pay_ways_changed', 'sw', 'Njia ambazo familia hukulipa zimebadilishwa', 'Kama si wewe, badilisha nenosiri lako sasa na uangalie namba.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

notify pgrst, 'reload schema';
commit;
