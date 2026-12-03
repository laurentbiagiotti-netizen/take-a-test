-- Épreuves supprimées : avant d'effacer une épreuve, on garde une copie de ses réglages (dont le mot-clé
-- d'agenda), de ses invitations et créneaux, et des copies et résultats de ses candidats.
-- Les questions, elles, rejoignent la banque (_archive_test_questions).
create table if not exists test_archives (
  id uuid primary key default gen_random_uuid(),
  test_id uuid not null,
  title text not null,
  formation text,
  deleted_at timestamptz not null default now(),
  deleted_by uuid references profiles(id) on delete set null,
  settings jsonb not null,
  invites jsonb not null default '[]'::jsonb,
  results jsonb not null default '[]'::jsonb,
  n_invites int not null default 0,
  n_results int not null default 0
);
create index if not exists test_archives_deleted_idx on test_archives (deleted_at desc);
alter table test_archives enable row level security;
drop policy if exists "archives staff read" on test_archives;
create policy "archives staff read" on test_archives for select to authenticated using (is_staff());
drop policy if exists "archives admin delete" on test_archives;
create policy "archives admin delete" on test_archives for delete to authenticated using (is_admin());

create or replace function public._archive_test_results() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_inv jsonb; v_res jsonb;
begin
  -- invitations et créneaux (le code d'accès, devenu inutile, n'est pas recopié)
  select coalesce(jsonb_agg(to_jsonb(i) - 'code' order by i.created_at), '[]'::jsonb) into v_inv
    from invites i where i.test_id = old.id;
  -- copies et résultats : note, détail par domaine et réponses de chaque candidat
  select coalesce(jsonb_agg(jsonb_build_object(
           'email', p.email, 'full_name', p.full_name, 'status', a.status,
           'started_at', a.started_at, 'submitted_at', a.submitted_at,
           'score', a.score, 'max_score', a.max_score,
           'report', case when a.status <> 'pending' then _attempt_report(a.id) end,
           'answers', (select coalesce(jsonb_agg(jsonb_build_object(
                         'position', q.position, 'type', q.type, 'domain', q.domain, 'prompt', left(q.prompt, 500),
                         'points', q.points, 'bonus', q.bonus, 'response', an.response, 'score', an.score,
                         'feedback', an.feedback) order by q.position), '[]'::jsonb)
                       from answers an join questions q on q.id = an.question_id where an.attempt_id = a.id))
         order by a.created_at), '[]'::jsonb) into v_res
    from attempts a join profiles p on p.id = a.candidate_id where a.test_id = old.id;
  insert into test_archives(test_id, title, formation, deleted_by, settings, invites, results, n_invites, n_results)
  values (old.id, old.title, old.formation, auth.uid(), to_jsonb(old), v_inv, v_res,
          jsonb_array_length(v_inv), jsonb_array_length(v_res));
  return old;
end; $$;
drop trigger if exists tests_archive_results on tests;
create trigger tests_archive_results before delete on tests for each row execute function _archive_test_results();
