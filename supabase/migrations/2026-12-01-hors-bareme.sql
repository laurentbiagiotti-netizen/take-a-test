-- Questions hors barème (bonus) : corrigées et visibles de l'équipe, jamais comptées dans la note.
-- Sert au repérage des profils avancés dans les épreuves d'admission (défis en fin d'épreuve).
alter table questions add column if not exists bonus boolean not null default false;

create or replace function public._finalize_attempt(p_attempt uuid, p_status attempt_status, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  r record;
  s numeric;
  resp jsonb;
  correct jsonb;
  v_total numeric := 0;
  v_max numeric := 0;
  v_partial boolean;
  v_good int; v_bad int; v_n int;
begin
  select * into a from attempts where id = p_attempt for update;
  if a.id is null or a.status not in ('pending', 'in_progress') then return; end if;
  select partial_points into v_partial from tests where id = a.test_id;

  for r in
    select q.id as qid, q.type, q.points, q.bonus, q.options, an.id as aid, an.response, an.auto_score, k.correct, qt.flag,
           jsonb_array_length(coalesce(qt.scenario->'objectives', '[]'::jsonb)) as n_obj, ts.done_ids,
           es.score_ratio, es.id as esid
    from questions q
    left join answers an on an.question_id = q.id and an.attempt_id = p_attempt
    left join answer_keys k on k.question_id = q.id
    left join question_terminals qt on qt.question_id = q.id
    left join terminal_states ts on ts.attempt_id = p_attempt and ts.question_id = q.id
    left join external_sessions es on es.attempt_id = p_attempt and es.question_id = q.id
    where q.id = any(coalesce(a.question_order, '{}'))
  loop
    if not r.bonus then v_max := v_max + r.points; end if;
    continue when r.type = 'long_text';
    if r.type in ('sql', 'password', 'blocks', 'subnet', 'netpuzzle', 'sokoban', 'robot', 'adsim', 'tickets', 'feed', 'evtx', 'bash', 'sim') then
      -- Noté par le serveur à l'enregistrement de la réponse (jamais par le navigateur)
      s := least(r.points, greatest(0, coalesce(r.auto_score, 0)));
    elsif r.type = 'external' then
      s := round(r.points * least(1, greatest(0, coalesce(r.score_ratio, 0))), 2);
      update external_sessions set final = true where id = r.esid;
    elsif r.type = 'mcq_multi' and v_partial and r.response is not null then
      -- Points partiels : bonnes cases cochées moins mauvaises, au prorata, jamais négatif
      v_n := jsonb_array_length(coalesce(r.correct, '[]'::jsonb));
      select count(*) filter (where x in (select jsonb_array_elements_text(r.correct))),
             count(*) filter (where x not in (select jsonb_array_elements_text(r.correct)))
        into v_good, v_bad from jsonb_array_elements_text(coalesce(r.response->'selected', '[]'::jsonb)) x;
      s := case when v_n = 0 then 0 else round(r.points * greatest(0, v_good - v_bad)::numeric / v_n, 2) end;
    else
      s := _grade(r.type, r.points, r.response, r.correct, r.flag, r.n_obj, coalesce(r.done_ids, '{}'));
    end if;
    if r.aid is null and r.type in ('terminal', 'external') and (s > 0 or r.esid is not null) then
      insert into answers(attempt_id, question_id, response, score)
      values (p_attempt, r.qid, case when r.type = 'external' then jsonb_build_object('completed', true) else '{}'::jsonb end, s);
    elsif r.aid is not null then
      update answers set score = s where id = r.aid;
    end if;
    if not r.bonus then v_total := v_total + s; end if;
  end loop;

  update attempts set status = p_status, submitted_at = now(), score = v_total,
         max_score = v_max, end_reason = p_reason, session_token_hash = null
   where id = p_attempt;

  perform _log(p_attempt, 'attempt_' || p_status::text,
               case when p_status = 'submitted' then 'info' else 'critical' end,
               jsonb_build_object('reason', p_reason, 'score', v_total, 'max_score', v_max), null);
  perform _enqueue_webhook('attempt.' || p_status::text, jsonb_build_object(
    'attempt_id', p_attempt, 'test_id', a.test_id, 'candidate_id', a.candidate_id,
    'candidate_email', (select email from profiles where id = a.candidate_id),
    'status', p_status, 'reason', p_reason, 'score', v_total, 'max_score', v_max,
    'violation_count', a.violation_count, 'submitted_at', now(),
    'admission', _attempt_report(p_attempt),
    'external_ref', (select i.external_ref from invites i join profiles pr on pr.email = i.email
                     where i.test_id = a.test_id and pr.id = a.candidate_id),
    'journal_last_hash', (select last_event_hash from attempts where id = p_attempt),
    'journal_events', (select event_seq from attempts where id = p_attempt)));
end; $$;

create or replace function public.grade_answer(p_actor uuid, p_answer uuid, p_score numeric, p_feedback text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  an answers;
  q questions;
  v_total numeric;
begin
  if not _is_staff_user(p_actor) then raise exception 'forbidden' using errcode = '42501'; end if;
  perform set_config('app.actor', p_actor::text, true);
  perform set_config('app.actor_role', (select role::text from profiles where id = p_actor), true);
  select * into an from answers where id = p_answer for update;
  if an.id is null then raise exception 'answer_not_found' using errcode = 'P0002'; end if;
  select * into q from questions where id = an.question_id;
  if q.type <> 'long_text' then raise exception 'auto_graded' using errcode = 'P0001'; end if;
  if not exists(select 1 from attempts where id = an.attempt_id and status in ('submitted', 'terminated', 'expired')) then
    raise exception 'attempt_not_finished' using errcode = 'P0001';
  end if;
  if p_score is not null and (p_score < 0 or p_score > q.points) then
    raise exception 'score_out_of_range' using errcode = 'P0001';
  end if;
  update answers set score = p_score, feedback = left(p_feedback, 5000), graded_by = p_actor where id = an.id;
  select coalesce(sum(x.score), 0) into v_total from answers x join questions xq on xq.id = x.question_id
   where x.attempt_id = an.attempt_id and not xq.bonus;
  update attempts set score = v_total where id = an.attempt_id and status in ('submitted', 'terminated', 'expired');
  perform _log(an.attempt_id, 'graded', 'info',
               jsonb_build_object('by', p_actor, 'question', q.id, 'score', p_score), null);
  return jsonb_build_object('ok', true, 'attempt_total', v_total);
end; $$;

create or replace function public._attempt_report(p_attempt uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a attempts; t tests; v_domains jsonb; v_below jsonb; v_score numeric; v_max numeric;
  v_s20 numeric; v_manual boolean; v_auto text; v_final text;
begin
  select * into a from attempts where id = p_attempt;
  if a.id is null then return null; end if;
  select * into t from tests where id = a.test_id;
  with d as (
    select coalesce(q.domain, 'Général') as domain, sum(q.points) as max, sum(coalesce(an.score, 0)) as score,
           bool_and(q.bonus) as bonus,
           coalesce(sum(q.points) filter (where not q.bonus), 0) as max_c,
           coalesce(sum(coalesce(an.score, 0)) filter (where not q.bonus), 0) as score_c
    from questions q
    left join answers an on an.question_id = q.id and an.attempt_id = a.id
    where q.id = any(coalesce(a.question_order, '{}'))
    group by 1
  ), f as (
    select d.*, case when d.max > 0 then round(d.score / d.max, 3) else null end as ratio,
           (t.domain_floors->>d.domain)::numeric as floor
    from d
  )
  select coalesce(jsonb_agg(jsonb_build_object('domain', domain, 'score', score, 'max', max, 'ratio', ratio,
           'bonus', bonus, 'floor', floor, 'below', floor is not null and ratio is not null and ratio < floor) order by domain), '[]'::jsonb),
         coalesce(jsonb_agg(domain order by domain) filter (where floor is not null and ratio is not null and ratio < floor), '[]'::jsonb),
         sum(score_c), sum(max_c)
    into v_domains, v_below, v_score, v_max from f;
  -- Réponse rédigée pas encore corrigée : rien n'est décidé tant qu'une personne ne l'a pas notée.
  select exists (select 1 from answers an join questions q on q.id = an.question_id
                 where an.attempt_id = a.id and q.type = 'long_text' and an.score is null
                   and q.id = any(coalesce(a.question_order, '{}'))) into v_manual;
  if a.score is not null and coalesce(a.max_score, 0) > 0 then
    v_s20 := round(a.score / a.max_score * 20, 2);
    v_auto := case
      when v_manual then 'review'
      when v_s20 < t.verdict_fail then 'fail'
      when v_s20 >= t.verdict_pass and jsonb_array_length(v_below) = 0
           and (t.pass_mark is null or a.score >= t.pass_mark) then 'pass'
      else 'review' end;
  end if;
  v_final := coalesce(a.verdict_override, v_auto);
  return jsonb_build_object(
    'score', coalesce(a.score, v_score), 'max_score', coalesce(a.max_score, v_max), 'pass_mark', t.pass_mark,
    'score20', v_s20, 'thresholds', jsonb_build_object('pass', t.verdict_pass, 'fail', t.verdict_fail),
    'needs_manual', v_manual,
    'verdict', v_final, 'verdict_label', _verdict_label(v_final),
    'verdict_auto', v_auto, 'verdict_auto_label', _verdict_label(v_auto),
    'verdict_override', case when a.verdict_override is null then null else jsonb_build_object(
        'verdict', a.verdict_override, 'reason', a.verdict_reason, 'at', a.verdict_at,
        'by', (select coalesce(full_name, email) from profiles where id = a.verdict_by)) end,
    'passed', case when v_final is null then null else v_final = 'pass' end,
    'below_floors', v_below, 'domains', v_domains);
end; $$;
