\set ON_ERROR_STOP 1
-- Suppression d'une épreuve : réglages, invitations, créneaux, copies et résultats sont gardés
insert into auth.users(id, email) values ('00000000-0000-0000-0000-00000000d001', 'prof-d@x.fr'), ('00000000-0000-0000-0000-00000000d002', 'cand-d@x.fr');
update profiles set role = 'admin' where id = '00000000-0000-0000-0000-00000000d001';
insert into tests(id, owner_id, title, formation, duration_minutes, is_published, pass_mark, agenda_keyword) values
  ('00000000-0000-0000-0000-0000000000d9', '00000000-0000-0000-0000-00000000d001', 'À supprimer', 'Bachelor 1 Cybersécurité', 30, true, 1, 'B1 Cyber');
insert into questions(id, test_id, position, type, prompt, options, points, domain) values
  ('00000000-0000-0000-0000-0000000d0001', '00000000-0000-0000-0000-0000000000d9', 0, 'mcq_single', 'Question gardée en archive', '[{"id":"a","text":"A"},{"id":"b","text":"B"}]', 1, 'Logique');
insert into answer_keys(question_id, correct) values ('00000000-0000-0000-0000-0000000d0001', '["a"]');
insert into invites(test_id, email, code, slot_at, extra_minutes) values
  ('00000000-0000-0000-0000-0000000000d9', 'cand-d@x.fr', 'DDD-EEE-FFF', '2026-12-10 09:00+01', 10),
  ('00000000-0000-0000-0000-0000000000d9', 'autre@x.fr', 'GGG-HHH-III', null, 0);
insert into attempts(id, test_id, candidate_id, status, started_at, deadline_at, question_order) values
  ('00000000-0000-0000-0000-0000000da001', '00000000-0000-0000-0000-0000000000d9', '00000000-0000-0000-0000-00000000d002', 'in_progress', now(), now() + interval '30 minutes',
   array['00000000-0000-0000-0000-0000000d0001']::uuid[]);
insert into answers(attempt_id, question_id, response) values ('00000000-0000-0000-0000-0000000da001', '00000000-0000-0000-0000-0000000d0001', '{"selected":["a"]}');
select _finalize_attempt('00000000-0000-0000-0000-0000000da001', 'submitted', 'manual');
delete from tests where id = '00000000-0000-0000-0000-0000000000d9';
do $$
declare a test_archives; r jsonb;
begin
  select * into a from test_archives where test_id = '00000000-0000-0000-0000-0000000000d9';
  if a.id is null then raise exception 'archive absente'; end if;
  if a.settings->>'agenda_keyword' <> 'B1 Cyber' or (a.settings->>'duration_minutes')::int <> 30 then raise exception 'réglages : %', a.settings; end if;
  if a.n_invites <> 2 or a.n_results <> 1 then raise exception 'compteurs : % invitations, % copies', a.n_invites, a.n_results; end if;
  if a.invites::text like '%DDD-EEE-FFF%' then raise exception 'code d''accès recopié'; end if;
  if not exists (select 1 from jsonb_array_elements(a.invites) i where i->>'email' = 'cand-d@x.fr' and i->>'slot_at' is not null and (i->>'extra_minutes')::int = 10) then raise exception 'créneau perdu : %', a.invites; end if;
  r := a.results->0;
  if r->>'email' <> 'cand-d@x.fr' or (r->>'score')::numeric <> 1 or (r->>'max_score')::numeric <> 1 then raise exception 'résultat : %', r; end if;
  if jsonb_array_length(r->'answers') <> 1 or r->'answers'->0->>'prompt' <> 'Question gardée en archive' then raise exception 'copie : %', r->'answers'; end if;
  if r->'report'->'domains'->0->>'domain' <> 'Logique' then raise exception 'rapport : %', r->'report'; end if;
  -- les questions rejoignent toujours la banque, et il ne reste rien de l'épreuve
  if not exists (select 1 from question_bank where prompt = 'Question gardée en archive') then raise exception 'banque'; end if;
  if exists (select 1 from attempts where test_id = '00000000-0000-0000-0000-0000000000d9') then raise exception 'copies restantes'; end if;
end $$;
