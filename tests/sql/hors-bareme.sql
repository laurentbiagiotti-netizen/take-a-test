\set ON_ERROR_STOP 1
insert into auth.users(id, email) values ('00000000-0000-0000-0000-00000000b001', 'prof-b@x.fr'), ('00000000-0000-0000-0000-00000000b002', 'cand-b@x.fr');
update profiles set role = 'admin' where id = '00000000-0000-0000-0000-00000000b001';
insert into tests(id, owner_id, title, duration_minutes, is_published, pass_mark) values ('00000000-0000-0000-0000-0000000000b9', '00000000-0000-0000-0000-00000000b001', 'Bonus', 30, true, 1);
insert into questions(id, test_id, position, type, prompt, options, points, domain, bonus) values
  ('00000000-0000-0000-0000-0000000b0001', '00000000-0000-0000-0000-0000000000b9', 0, 'mcq_single', 'Q1', '[{"id":"a","text":"A"},{"id":"b","text":"B"}]', 1, 'Logique', false),
  ('00000000-0000-0000-0000-0000000b0002', '00000000-0000-0000-0000-0000000000b9', 1, 'mcq_single', 'Q2', '[{"id":"a","text":"A"},{"id":"b","text":"B"}]', 1, 'Logique', false),
  ('00000000-0000-0000-0000-0000000b0003', '00000000-0000-0000-0000-0000000000b9', 2, 'short_answer', 'Port SSH ?', '{}', 3, 'Bonus', true);
insert into answer_keys(question_id, correct) values
  ('00000000-0000-0000-0000-0000000b0001', '["a"]'), ('00000000-0000-0000-0000-0000000b0002', '["a"]'),
  ('00000000-0000-0000-0000-0000000b0003', '{"answers":["22"],"case_sensitive":false}');
insert into attempts(id, test_id, candidate_id, status, started_at, deadline_at, question_order) values
  ('00000000-0000-0000-0000-0000000ba001', '00000000-0000-0000-0000-0000000000b9', '00000000-0000-0000-0000-00000000b002', 'in_progress', now(), now() + interval '30 minutes',
   array['00000000-0000-0000-0000-0000000b0001', '00000000-0000-0000-0000-0000000b0002', '00000000-0000-0000-0000-0000000b0003']::uuid[]);
insert into answers(attempt_id, question_id, response) values
  ('00000000-0000-0000-0000-0000000ba001', '00000000-0000-0000-0000-0000000b0001', '{"selected":["a"]}'),
  ('00000000-0000-0000-0000-0000000ba001', '00000000-0000-0000-0000-0000000b0002', '{"selected":["b"]}'),
  ('00000000-0000-0000-0000-0000000ba001', '00000000-0000-0000-0000-0000000b0003', '{"text":" 22 "}');
do $$
declare a attempts; r jsonb; s numeric; d jsonb;
begin
  perform _finalize_attempt('00000000-0000-0000-0000-0000000ba001', 'submitted', 'manual');
  select * into a from attempts where id = '00000000-0000-0000-0000-0000000ba001';
  -- la question bonus (3 points, réussie) ne compte ni dans la note ni dans le total
  if a.score <> 1 or a.max_score <> 2 then raise exception 'note % / % au lieu de 1 / 2', a.score, a.max_score; end if;
  -- mais elle est corrigée : l'équipe voit son résultat
  select score into s from answers where attempt_id = a.id and question_id = '00000000-0000-0000-0000-0000000b0003';
  if s <> 3 then raise exception 'bonus non corrigé : %', s; end if;
  r := _attempt_report(a.id);
  if (r->>'score')::numeric <> 1 or (r->>'max_score')::numeric <> 2 then raise exception 'rapport : %', r; end if;
  select x into d from jsonb_array_elements(r->'domains') x where x->>'domain' = 'Bonus';
  if (d->>'bonus')::boolean is not true or (d->>'score')::numeric <> 3 then raise exception 'domaine bonus : %', d; end if;
  select x into d from jsonb_array_elements(r->'domains') x where x->>'domain' = 'Logique';
  if (d->>'bonus')::boolean is not false then raise exception 'domaine normal marqué bonus : %', d; end if;
end $$;
