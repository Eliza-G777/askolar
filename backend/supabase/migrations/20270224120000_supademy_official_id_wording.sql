-- Supademy: "official ID", not "Fayda ID" -- Supademy works in any country, and Fayda is Ethiopia's own national ID.
-- Safe to run again.
update public.app_settings
set value = jsonb_set(value, '{tutor_agreement}', to_jsonb(replace(value->>'tutor_agreement', 'Fayda ID', 'official ID')))
where key = 'tutors' and value ? 'tutor_agreement' and value->>'tutor_agreement' like '%Fayda ID%';
