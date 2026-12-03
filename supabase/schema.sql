-- ============================================================================
-- Cybersup Exam (fork durci de Take A Test) : schéma complet Supabase
-- A exécuter une fois dans l'éditeur SQL Supabase sur un projet neuf.
--
-- Principe de sécurité : le candidat n'a AUCUN accès direct aux tables
-- d'examen. Toutes ses actions passent par le serveur Next.js, qui vérifie
-- Safe Exam Browser, la session unique et le chrono, puis appelle les
-- fonctions exam_* ci-dessous (réservées au rôle service_role).
-- ============================================================================

------------------------------------------------------------
-- Types
------------------------------------------------------------
create type user_role as enum ('admin', 'proctor', 'candidate');
create type question_type as enum ('mcq_single', 'mcq_multi', 'long_text', 'terminal',
                                   'ordering', 'matching', 'hotspot', 'short_answer', 'external',
                                   'sql', 'decode', 'password', 'blocks', 'headers', 'subnet', 'netpuzzle',
                                   'sokoban', 'robot', 'adsim', 'tickets', 'feed', 'evtx', 'bash', 'sim');
create type attempt_status as enum ('pending', 'in_progress', 'submitted', 'terminated', 'expired');
create type identity_status as enum ('not_required', 'pending', 'submitted', 'verified', 'rejected');

------------------------------------------------------------
-- Tables
------------------------------------------------------------
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  full_name text,
  first_name text check (first_name is null or length(first_name) <= 80),
  last_name text check (last_name is null or length(last_name) <= 80),
  role user_role not null default 'candidate',
  created_at timestamptz not null default now()
);

create table tests (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references profiles(id) on delete cascade,
  title text not null check (length(title) between 1 and 200),
  description text,
  duration_minutes int not null default 30 check (duration_minutes between 1 and 600),
  is_published boolean not null default false,
  require_seb boolean not null default false,
  invite_only boolean not null default true,
  require_id_check boolean not null default false,
  require_webcam boolean not null default true,
  id_verify_before_start boolean not null default false,
  seb_accept_config_key boolean not null default false,
  linear_navigation boolean not null default true,
  draw_count int check (draw_count is null or draw_count > 0),
  -- Activités pratiques tirées au hasard pour chaque candidat, dans la limite de N minutes (null = toutes)
  activity_minutes int check (activity_minutes is null or activity_minutes between 1 and 600),
  shuffle_questions boolean not null default true,
  shuffle_options boolean not null default true,
  max_violations int not null default 3 check (max_violations between 1 and 50),
  -- Au N-ième avertissement, pause et scan à 360° de la pièce au téléphone (0 = jamais)
  room_scan_after int not null default 0 check (room_scan_after between 0 and 50),
  -- Chronométrage : durée totale (global) ou temps par question (question), sans retour
  timing text not null default 'global' check (timing in ('global', 'question')),
  question_time_s int not null default 60 check (question_time_s between 10 and 3600),
  -- QCM à plusieurs réponses : points partiels (bonnes cases moins mauvaises, au prorata)
  partial_points boolean not null default false,
  -- Réponses anormalement rapides : alerte après 3 réponses de suite en moins de N s (0 = désactivé)
  fast_answer_s int not null default 4 check (fast_answer_s between 0 and 60),
  allow_resume boolean not null default false,
  grace_seconds int not null default 30 check (grace_seconds between 0 and 600),
  opens_at timestamptz,
  closes_at timestamptz,
  -- Photos et pièces d'identité supprimées après ce délai (CNIL, délib. 2023-058 : pas de
  -- conservation hors suspicion) ; 60 jours de plus si l'équipe a signalé une suspicion de fraude.
  retention_days int not null default 30 check (retention_days between 1 and 3650),
  -- Admission : seuil global, plancher par domaine ({"Réflexes cyber": 0.3} = 30 % minimum),
  -- grille d'entretien oral affichée sur la fiche jury (Markdown).
  pass_mark numeric check (pass_mark is null or pass_mark >= 0),
  domain_floors jsonb not null default '{}'::jsonb,
  interview_guide text check (interview_guide is null or length(interview_guide) <= 50000),
  -- Résultat sur 20 : « Test réussi » à partir de verdict_pass, « Test échoué » sous
  -- verdict_fail, « À statuer » entre les deux (et dès qu'une réponse reste à corriger).
  -- Formation visée (import Excel : garde les questions de cette formation et les communes)
  formation text check (formation is null or length(formation) <= 100),
  verdict_pass numeric not null default 10 check (verdict_pass between 0 and 20),
  verdict_fail numeric not null default 8 check (verdict_fail between 0 and 20),
  created_at timestamptz not null default now(),
  check (opens_at is null or closes_at is null or opens_at < closes_at),
  check (verdict_fail <= verdict_pass)
);

-- Secrets du test : jamais lisibles par un candidat (admin uniquement).
create table test_secrets (
  test_id uuid primary key references tests(id) on delete cascade,
  access_code text,
  seb_browser_exam_keys text[] not null default '{}',
  seb_config_keys text[] not null default '{}',
  seb_quit_password_hash text,
  seb_exam_key_salt text
);

-- Les questions ne contiennent jamais la bonne réponse (voir answer_keys).
create table questions (
  id uuid primary key default gen_random_uuid(),
  test_id uuid not null references tests(id) on delete cascade,
  position int not null default 0,
  type question_type not null,
  prompt text not null,
  -- Contenu public de la question, selon le type :
  --   mcq_*        [{id, text, image_url?}]
  --   ordering     [{id, text}]                     (servi toujours mélangé)
  --   matching     {left: [{id, text}], right: [{id, text}]}  (droite mélangée)
  --   hotspot      {layout: code|log|email|table, multi, header?, columns?, segments: [{id, text|cells}]}
  --   short_answer {data?: {kind: table|text, ...}, placeholder?}
  options jsonb,
  points numeric not null default 1 check (points >= 0),
  image_url text,
  -- Compétence évaluée (scores par domaine, planchers, statistiques)
  domain text check (domain is null or length(domain) <= 100),
  -- Variantes jumelles : une seule question par groupe est tirée pour chaque candidat
  variant_group text check (variant_group is null or length(variant_group) <= 100),
  -- Explication de la bonne réponse (équipe et fiche de correction, jamais le candidat)
  explanation text check (explanation is null or length(explanation) <= 5000),
  -- Question hors barème : corrigée et visible de l'équipe, jamais comptée dans la note ni le total
  bonus boolean not null default false,
  -- Temps propre à la question quand l'épreuve est chronométrée question par question
  time_limit_s int check (time_limit_s is null or time_limit_s between 5 and 3600)
);
create index on questions(test_id);

create table answer_keys (
  question_id uuid primary key references questions(id) on delete cascade,
  -- mcq : [ids] · ordering : [ids dans l'ordre] · matching : {gauche: droite}
  -- hotspot : [ids des segments à repérer] · short_answer : {answers: [...], case_sensitive}
  correct jsonb
);

-- Questions « terminal » : système de fichiers simulé et flag attendu.
-- Admin uniquement : le scénario n'est jamais envoyé au navigateur, les
-- commandes sont interprétées par le serveur.
create table question_terminals (
  question_id uuid primary key references questions(id) on delete cascade,
  scenario jsonb not null,
  flag text check (flag is null or length(flag) between 1 and 200)
);

-- Questions « exercice externe » : l'exercice se passe dans un outil de
-- l'école (Crime GeoGuess, Cybersup OS…) ouvert dans l'épreuve.
--   tool      : identifiant de l'outil (voir lib/external/tools.ts)
--   scenario  : ce que l'outil reçoit (cas imposés, mails à trier…), sans corrigé
--   answer_key: corrigé gardé ici quand c'est la plateforme qui note
--               (outils sans serveur, comme Cybersup OS) ; jamais envoyé
-- Admin uniquement : rien de cette table n'est lu par le navigateur.
create table question_externals (
  question_id uuid primary key references questions(id) on delete cascade,
  tool text not null check (tool ~ '^[a-z0-9_-]{2,30}$'),
  scenario jsonb not null default '{}'::jsonb,
  answer_key jsonb,
  time_limit_s int check (time_limit_s is null or time_limit_s between 30 and 7200),
  label text check (label is null or length(label) <= 200)
);


create table attempts (
  id uuid primary key default gen_random_uuid(),
  test_id uuid not null references tests(id) on delete cascade,
  candidate_id uuid not null references profiles(id) on delete cascade,
  status attempt_status not null default 'pending',
  created_at timestamptz not null default now(),
  unlocked boolean not null default false,
  started_at timestamptz,
  deadline_at timestamptz,
  extra_minutes int not null default 0 check (extra_minutes between 0 and 600),
  submitted_at timestamptz,
  score numeric,
  max_score numeric,
  question_order uuid[],
  option_orders jsonb,
  violation_count int not null default 0,
  session_token_hash text,
  session_started_at timestamptz,
  last_seen_at timestamptz,
  client_ip text,
  user_agent text,
  identity_status identity_status not null default 'not_required',
  identity_paths jsonb,
  identity_note text,
  end_reason text,
  media_purged_at timestamptz,
  event_seq int not null default 0,
  last_event_hash text,
  request_nonce_hash text,
  current_index int not null default 0,
  q_started_at timestamptz,
  q_deadline_at timestamptz,
  fast_streak int not null default 0,
  -- Le candidat a coché « j'ai pris connaissance de la notice » avant de commencer
  notice_ack_at timestamptz,
  recent_nonce_hashes text[] not null default '{}',
  resume_allowed boolean not null default false,
  -- Suspicion de fraude retenue par une personne de l'équipe (jamais automatique)
  suspicion_at timestamptz,
  suspicion_note text,
  -- Décision forcée par l'équipe (toujours motivée et journalisée)
  verdict_override text check (verdict_override is null or verdict_override in ('pass', 'review', 'fail')),
  verdict_reason text check (verdict_reason is null or length(verdict_reason) <= 1000),
  -- Sans clé étrangère vers profiles : une seconde relation attempts -> profiles
  -- rendrait ambiguës les jointures « candidate:profiles(...) » de l'API.
  verdict_by uuid,
  verdict_at timestamptz,
  -- Pause (scan de la pièce demandé) : le chrono est gelé jusqu'à la reprise
  paused_at timestamptz,
  pause_reason text check (pause_reason is null or pause_reason in ('room_scan')),
  scan_token_hash text,
  scan_token_at timestamptz,
  unique (test_id, candidate_id)
);
create index on attempts(status, deadline_at);

create table answers (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references attempts(id) on delete cascade,
  question_id uuid not null references questions(id) on delete cascade,
  response jsonb,
  score numeric,
  -- Note calculée par le serveur (SQL, mots de passe, pare-feu) à chaque enregistrement
  auto_score numeric,
  feedback text,
  graded_by uuid references profiles(id) on delete set null,
  updated_at timestamptz not null default now(),
  unique (attempt_id, question_id)
);

create table invites (
  id uuid primary key default gen_random_uuid(),
  test_id uuid not null references tests(id) on delete cascade,
  email text not null check (email = lower(email)),
  code text not null unique,
  used_at timestamptz,
  used_by uuid references profiles(id) on delete set null,
  -- Tiers-temps réglé à l'avance (minutes ajoutées à la durée de l'épreuve)
  extra_minutes int not null default 0 check (extra_minutes between 0 and 600),
  full_name text check (full_name is null or length(full_name) <= 200),
  -- Identifiant du candidat dans l'outil d'origine (HubSpot, Grimp…)
  external_ref text check (external_ref is null or length(external_ref) <= 200),
  -- Aperçu par un admin : l'épreuve s'ouvre même non publiée, pour ce seul compte
  preview boolean not null default false,
  created_at timestamptz not null default now(),
  unique (test_id, email)
);

-- Journal de surveillance : append-only et chaîné par hash (inaltérable).
create table proctor_events (
  id bigserial primary key,
  attempt_id uuid not null references attempts(id) on delete cascade,
  kind text not null,
  severity text not null default 'info' check (severity in ('info', 'warning', 'violation', 'critical')),
  detail jsonb,
  ip text,
  created_at timestamptz not null default clock_timestamp(),
  seq int,
  prev_hash text,
  hash text
);
create index on proctor_events(attempt_id, id);

-- API : clés hachées à portées (scopes), quotas, audit.
create table api_keys (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  prefix text not null unique,
  key_hash text not null,
  scopes text[] not null default '{}',
  created_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  expires_at timestamptz,
  last_used_at timestamptz,
  revoked_at timestamptz
);

alter table api_keys add column allowed_cidrs text[] not null default '{}';
alter table api_keys add column require_signature boolean not null default true;
alter table api_keys add column signing_secret_enc text;

-- Anti-rejeu : chaque nonce de requête signée n'est accepté qu'une fois.
create table api_nonces (
  key_id uuid not null references api_keys(id) on delete cascade,
  nonce text not null,
  created_at timestamptz not null default now(),
  primary key (key_id, nonce)
);

-- Journal des actions d'administration (qui a changé quoi, quand).
create table admin_audit (
  id bigserial primary key,
  actor uuid,
  actor_role text,
  table_name text not null,
  op text not null,
  row_id text,
  changed jsonb,
  created_at timestamptz not null default now()
);

create table terminal_history (
  id bigserial primary key,
  attempt_id uuid not null references attempts(id) on delete cascade,
  question_id uuid not null references questions(id) on delete cascade,
  cwd text,
  command text not null,
  created_at timestamptz not null default now()
);
create index on terminal_history(attempt_id, id);

-- État de la machine simulée de chaque candidat pour chaque question
-- terminal (fichiers modifiés, processus tués…) et missions accomplies.
create table terminal_states (
  attempt_id uuid not null references attempts(id) on delete cascade,
  question_id uuid not null references questions(id) on delete cascade,
  state jsonb not null,
  done_ids text[] not null default '{}',
  total int not null default 0,
  updated_at timestamptz not null default now(),
  primary key (attempt_id, question_id)
);

-- Une session par candidat et par exercice externe. Le nonce lie le jeton
-- de lancement à la session ; seq empêche de rejouer un ancien résultat.
create table external_sessions (
  id uuid primary key default gen_random_uuid(),
  attempt_id uuid not null references attempts(id) on delete cascade,
  question_id uuid not null references questions(id) on delete cascade,
  tool text not null,
  nonce text not null,
  launched_at timestamptz not null default now(),
  deadline_at timestamptz not null,
  last_seq bigint not null default 0,
  score_ratio numeric check (score_ratio is null or score_ratio between 0 and 1),
  raw_score numeric,
  raw_max numeric,
  details jsonb,
  completed boolean not null default false,
  final boolean not null default false,
  updated_at timestamptz not null default now(),
  unique (attempt_id, question_id)
);

create table api_rate (
  key_id uuid not null references api_keys(id) on delete cascade,
  window_start timestamptz not null,
  hits int not null default 0,
  primary key (key_id, window_start)
);

create table api_audit (
  id bigserial primary key,
  key_id uuid references api_keys(id) on delete set null,
  method text not null,
  path text not null,
  status int not null,
  ip text,
  created_at timestamptz not null default now()
);

-- Webhooks : abonnements + boîte d'envoi (outbox) remplie par la base.
create table webhooks (
  id uuid primary key default gen_random_uuid(),
  url text not null check (url ~ '^https://'),
  secret text not null,
  events text[] not null default '{attempt.submitted,attempt.terminated,attempt.expired}',
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table webhook_outbox (
  id bigserial primary key,
  webhook_id uuid not null references webhooks(id) on delete cascade,
  event text not null,
  payload jsonb not null,
  attempts int not null default 0,
  next_try_at timestamptz not null default now(),
  delivered_at timestamptz,
  last_error text,
  created_at timestamptz not null default now()
);
create index on webhook_outbox(next_try_at) where delivered_at is null;

------------------------------------------------------------
-- Fonctions utilitaires de rôle
------------------------------------------------------------
-- Le staff doit être authentifié en double facteur (TOTP, niveau aal2) :
-- un mot de passe volé ne suffit pas à lire ou modifier quoi que ce soit.
-- Réglable : platform_settings.staff_mfa (et STAFF_MFA côté serveur).
create table platform_settings (
  id boolean primary key default true check (id),
  staff_mfa boolean not null default true
);
insert into platform_settings(id) values (true);
alter table platform_settings enable row level security;
revoke all on platform_settings from anon, authenticated;

create or replace function public._mfa_ok() returns boolean
language sql stable security definer set search_path = public as $$
  select not coalesce((select staff_mfa from platform_settings where id), true)
      or coalesce(auth.jwt()->>'aal', '') = 'aal2';
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select _mfa_ok() and exists(select 1 from profiles where id = auth.uid() and role = 'admin');
$$;

create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select _mfa_ok() and exists(select 1 from profiles where id = auth.uid() and role in ('admin', 'proctor'));
$$;

create or replace function public._is_staff_user(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists(select 1 from profiles where id = p_user and role in ('admin', 'proctor'));
$$;

create or replace function public._is_admin_user(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists(select 1 from profiles where id = p_user and role = 'admin');
$$;

create or replace function public._sha256(p text) returns text
language sql immutable as $$
  select encode(sha256(convert_to(coalesce(p, ''), 'UTF8')), 'hex');
$$;

------------------------------------------------------------
-- Row-Level Security : par défaut tout est fermé
------------------------------------------------------------
alter table profiles enable row level security;
alter table tests enable row level security;
alter table test_secrets enable row level security;
alter table questions enable row level security;
alter table answer_keys enable row level security;
alter table attempts enable row level security;
alter table answers enable row level security;
alter table invites enable row level security;
alter table proctor_events enable row level security;
alter table api_keys enable row level security;
alter table api_rate enable row level security;
alter table api_audit enable row level security;
alter table webhooks enable row level security;
alter table webhook_outbox enable row level security;
alter table question_terminals enable row level security;
alter table api_nonces enable row level security;
alter table admin_audit enable row level security;
alter table terminal_history enable row level security;
alter table terminal_states enable row level security;
alter table question_externals enable row level security;
alter table external_sessions enable row level security;

-- Aucun accès anonyme, et aucun droit d'écriture implicite sur les profils.
revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke insert, update, delete on profiles from authenticated;
revoke truncate, references, trigger on all tables in schema public from authenticated;

-- profiles : chacun lit le sien, le staff lit tout. Le rôle n'est JAMAIS
-- modifiable par l'utilisateur (aucune politique UPDATE, droit révoqué).
create policy "profiles self or staff read" on profiles for select to authenticated
  using (id = auth.uid() or is_staff());

-- tests : admin gère, staff lit, le candidat ne voit pas les tables
-- directement (il passe par my_dashboard()).
create policy "tests admin all" on tests for all to authenticated
  using (is_admin()) with check (is_admin());
create policy "tests staff read" on tests for select to authenticated
  using (is_staff());

create policy "secrets admin all" on test_secrets for all to authenticated
  using (is_admin()) with check (is_admin());

create policy "questions admin all" on questions for all to authenticated
  using (is_admin()) with check (is_admin());
create policy "questions staff read" on questions for select to authenticated
  using (is_staff());

create policy "keys admin all" on answer_keys for all to authenticated
  using (is_admin()) with check (is_admin());
create policy "terminals admin all" on question_terminals for all to authenticated
  using (is_admin()) with check (is_admin());
create policy "terminal history staff read" on terminal_history for select to authenticated
  using (is_staff());

-- Banque de questions : questions réutilisables, classées par niveau et par domaine.
-- Elles ne sont jamais servies aux candidats directement : on les copie dans une épreuve.
create table if not exists question_bank (
  id uuid primary key default gen_random_uuid(),
  level text not null default 'Tous' check (length(level) between 1 and 40),
  domain text check (domain is null or length(domain) <= 100),
  type question_type not null,
  prompt text not null check (length(prompt) between 1 and 20000),
  options jsonb,
  correct jsonb,
  points numeric not null default 1 check (points >= 0 and points <= 1000),
  explanation text check (explanation is null or length(explanation) <= 5000),
  image_url text,
  time_limit_s int check (time_limit_s is null or time_limit_s between 5 and 3600),
  terminal jsonb,
  external jsonb,
  source text check (source is null or length(source) <= 200),
  created_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists question_bank_level_domain on question_bank (level, domain);
alter table question_bank enable row level security;
drop policy if exists "bank admin all" on question_bank;
create policy "bank admin all" on question_bank for all to authenticated using (is_admin()) with check (is_admin());
drop policy if exists "bank staff read" on question_bank;
create policy "bank staff read" on question_bank for select to authenticated using (is_staff());
revoke all on question_bank from anon;
create policy "terminal states staff read" on terminal_states for select to authenticated
  using (is_staff());
create policy "externals admin all" on question_externals for all to authenticated
  using (is_admin()) with check (is_admin());
create policy "external sessions staff read" on external_sessions for select to authenticated
  using (is_staff());
create policy "admin audit read" on admin_audit for select to authenticated using (is_admin());

create policy "attempts staff read" on attempts for select to authenticated
  using (is_staff());

create policy "answers staff read" on answers for select to authenticated
  using (is_staff());

create policy "invites admin all" on invites for all to authenticated
  using (is_admin()) with check (is_admin());

create policy "events staff read" on proctor_events for select to authenticated
  using (is_staff());

create policy "api keys admin read" on api_keys for select to authenticated using (is_admin());
create policy "api audit admin read" on api_audit for select to authenticated using (is_admin());
create policy "webhooks admin all" on webhooks for all to authenticated
  using (is_admin()) with check (is_admin());
create policy "outbox admin read" on webhook_outbox for select to authenticated using (is_admin());

------------------------------------------------------------
-- Journal chaîné : chaque événement porte un numéro de séquence et le hash
-- du précédent ; la tentative garde le dernier numéro et le dernier hash
-- (ancre). Modification, suppression ou troncature : chaîne cassée.
------------------------------------------------------------
create or replace function public._event_hash(e proctor_events) returns text
language sql immutable as $$
  select _sha256(
    coalesce(e.prev_hash, 'GENESIS') || '|' || e.seq::text || '|' || e.attempt_id::text || '|' ||
    e.kind || '|' || e.severity || '|' || coalesce(e.detail::text, '') || '|' || coalesce(e.ip, '') || '|' ||
    to_char(e.created_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US')
  );
$$;

create or replace function public._proctor_events_chain() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_seq int; v_prev text;
begin
  -- Verrou sur la tentative : sérialise les insertions d'une même tentative.
  select event_seq, last_event_hash into v_seq, v_prev from attempts where id = new.attempt_id for update;
  new.created_at := clock_timestamp();
  new.seq := v_seq + 1;
  new.prev_hash := v_prev;
  new.hash := _event_hash(new);
  update attempts set event_seq = new.seq, last_event_hash = new.hash where id = new.attempt_id;
  return new;
end; $$;

create trigger proctor_events_chain before insert on proctor_events
  for each row execute function _proctor_events_chain();

create or replace function public._proctor_events_immutable() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' then raise exception 'proctor_events est en ajout seul'; end if;
  -- Suppression autorisée uniquement en cascade (tentative supprimée).
  if exists(select 1 from attempts where id = old.attempt_id) then
    raise exception 'proctor_events est en ajout seul';
  end if;
  return old;
end; $$;

create trigger proctor_events_no_update before update or delete on proctor_events
  for each row execute function _proctor_events_immutable();

create or replace function public.verify_event_chain(p_attempt uuid)
returns table(valid boolean, events int, first_broken_id bigint)
language plpgsql stable security definer set search_path = public as $$
declare
  r proctor_events;
  prev text := null;
  n int := 0;
  a attempts;
begin
  select * into a from attempts where id = p_attempt;
  for r in select * from proctor_events where attempt_id = p_attempt order by seq loop
    n := n + 1;
    if r.seq <> n or r.prev_hash is distinct from prev or r.hash is distinct from _event_hash(r) then
      return query select false, n, r.id; return;
    end if;
    prev := r.hash;
  end loop;
  if a.id is not null and (a.event_seq <> n or a.last_event_hash is distinct from prev) then
    return query select false, n, null::bigint; return;  -- fin du journal tronquée
  end if;
  return query select true, n, null::bigint;
end; $$;

------------------------------------------------------------
-- Intégrité : une fois qu'un candidat a commencé, les questions du test
-- ne peuvent plus être supprimées ni changer de type, d'options ou de
-- barème (sinon les copies seraient corrompues). Dupliquer le test.
------------------------------------------------------------
-- Copie d'aperçu d'un admin (« Tester l'épreuve ») : ni verrou des questions, ni statistiques.
create or replace function public._preview_attempt(p_test uuid, p_candidate uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from invites i join profiles p on p.email = i.email
                  where i.test_id = p_test and i.preview and p.id = p_candidate);
$$;

create or replace function public._questions_locked() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_test uuid := coalesce(old.test_id, new.test_id);
begin
  if exists(select 1 from tests where id = v_test)
     and exists(select 1 from attempts a where a.test_id = v_test and a.status <> 'pending'
                and not _preview_attempt(a.test_id, a.candidate_id)) then
    if tg_op = 'DELETE'
       or new.type is distinct from old.type
       or new.options is distinct from old.options
       or new.points is distinct from old.points
       or new.test_id is distinct from old.test_id then
      raise exception 'questions_locked' using errcode = 'P0001',
        hint = 'Des candidats ont déjà composé : dupliquez le test pour le modifier.';
    end if;
  end if;
  return coalesce(new, old);
end; $$;

create trigger questions_locked before update or delete on questions
  for each row execute function _questions_locked();

------------------------------------------------------------
-- Journal des actions d'administration. Les valeurs secrètes (codes,
-- clés, flags, bonnes réponses) ne sont jamais recopiées : seulement le
-- nom des colonnes modifiées.
------------------------------------------------------------
create or replace function public._admin_audit() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_old jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  v_new jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  v_cols jsonb;
  v_secret boolean := tg_table_name in ('test_secrets', 'answer_keys', 'question_terminals', 'question_externals', 'invites', 'api_keys', 'webhooks');
begin
  if tg_op = 'UPDATE' then
    select jsonb_object_agg(k, case when v_secret then '"(masqué)"'::jsonb else v_new->k end)
      into v_cols from jsonb_object_keys(v_new) k where v_new->k is distinct from v_old->k;
    if v_cols is null then return new; end if;
  elsif not v_secret then
    v_cols := null;
  end if;
  insert into admin_audit(actor, actor_role, table_name, op, row_id, changed)
  values (coalesce(auth.uid(), nullif(current_setting('app.actor', true), '')::uuid),
          coalesce(nullif(current_setting('app.actor_role', true), ''), auth.jwt()->>'role'), tg_table_name, tg_op,
          coalesce(v_new->>'id', v_old->>'id', v_new->>'test_id', v_old->>'test_id', v_new->>'question_id', v_old->>'question_id'),
          v_cols);
  return coalesce(new, old);
end; $$;

create trigger audit_tests after insert or update or delete on tests for each row execute function _admin_audit();
create trigger audit_test_secrets after insert or update or delete on test_secrets for each row execute function _admin_audit();
create trigger audit_questions after insert or update or delete on questions for each row execute function _admin_audit();
create trigger audit_answer_keys after insert or update or delete on answer_keys for each row execute function _admin_audit();
create trigger audit_question_terminals after insert or update or delete on question_terminals for each row execute function _admin_audit();
create trigger audit_question_externals after insert or update or delete on question_externals for each row execute function _admin_audit();
create trigger audit_invites after insert or update or delete on invites for each row execute function _admin_audit();
create trigger audit_profiles after update on profiles for each row execute function _admin_audit();
create trigger audit_api_keys after insert or update or delete on api_keys for each row execute function _admin_audit();
create trigger audit_webhooks after insert or update or delete on webhooks for each row execute function _admin_audit();
create trigger audit_answers_grading after update of score, feedback on answers for each row
  when (coalesce(current_setting('app.actor', true), '') <> '')
  execute function _admin_audit();

create or replace function public._admin_audit_immutable() returns trigger
language plpgsql as $$ begin raise exception 'admin_audit est en ajout seul'; end; $$;
create trigger admin_audit_no_change before update or delete on admin_audit
  for each row execute function _admin_audit_immutable();

------------------------------------------------------------
-- Inscription : toujours candidat.
------------------------------------------------------------
-- Espace admin : connexion Google réservée aux adresses de staff_allowlist (voir migration 2026-11-16).
create table if not exists public.staff_allowlist (
  email text primary key check (email = lower(email)),
  role user_role not null default 'admin',
  full_name text,
  created_at timestamptz not null default now()
);
alter table public.staff_allowlist enable row level security;
revoke all on public.staff_allowlist from anon, authenticated;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_role user_role;
begin
  select role into v_role from staff_allowlist where email = lower(new.email);
  if coalesce(new.raw_app_meta_data->>'provider', '') = 'google' and v_role is null then
    raise exception 'sso_non_autorise' using errcode = '42501';
  end if;
  insert into public.profiles (id, email, full_name, role)
  values (new.id, lower(new.email),
          left(coalesce(new.raw_user_meta_data->>'full_name', new.email), 200),
          coalesce(v_role, 'candidate'::user_role))
  on conflict (id) do nothing;
  return new;
end; $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

------------------------------------------------------------
-- Interne : écriture d'un événement + webhooks
------------------------------------------------------------
create or replace function public._log(p_attempt uuid, p_kind text, p_severity text, p_detail jsonb, p_ip text)
returns void language sql security definer set search_path = public as $$
  insert into proctor_events(attempt_id, kind, severity, detail, ip)
  values (p_attempt, p_kind, p_severity, p_detail, p_ip);
$$;

create or replace function public._enqueue_webhook(p_event text, p_payload jsonb)
returns void language sql security definer set search_path = public as $$
  insert into webhook_outbox(webhook_id, event, payload)
  select id, p_event, jsonb_build_object('event', p_event, 'created_at', now(), 'data', p_payload)
  from webhooks where active and p_event = any(events);
$$;

------------------------------------------------------------
-- Interne : barème d'une réponse (crédit partiel selon le type)
------------------------------------------------------------
create or replace function public._norm(t text, cs boolean) returns text
language sql immutable as $$
  select case when cs then x else lower(x) end from (select regexp_replace(trim(coalesce(t, '')), '\s+', ' ', 'g') as x) y;
$$;

create or replace function public._grade(p_type question_type, p_points numeric, p_resp jsonb, p_key jsonb,
                                         p_flag text, p_n_obj int, p_done text[])
returns numeric language plpgsql immutable as $$
declare
  n int; ok int; tp int; fp int; units int; done int;
begin
  if p_type in ('mcq_single', 'mcq_multi') then
    if p_resp is null or jsonb_array_length(coalesce(p_key, '[]')) = 0 then return 0; end if;
    if jsonb_array_length(coalesce(p_resp->'selected', '[]')) = jsonb_array_length(p_key)
       and not exists (select 1 from jsonb_array_elements_text(coalesce(p_resp->'selected', '[]')) x
                       where x not in (select jsonb_array_elements_text(p_key))) then return p_points; end if;
    return 0;
  elsif p_type = 'ordering' then
    n := jsonb_array_length(coalesce(p_key, '[]'));
    if n = 0 or p_resp is null then return 0; end if;
    select count(*) into ok from jsonb_array_elements_text(p_key) with ordinality k(v, i)
      where (p_resp->'order'->>(i::int - 1)) = k.v;
    return round(p_points * ok / n, 2);
  elsif p_type = 'matching' then
    select count(*) into n from jsonb_object_keys(coalesce(p_key, '{}'));
    if n = 0 or p_resp is null then return 0; end if;
    select count(*) into ok from jsonb_each_text(p_key) k where p_resp->'pairs'->>k.key = k.value;
    return round(p_points * ok / n, 2);
  elsif p_type = 'hotspot' then
    n := jsonb_array_length(coalesce(p_key, '[]'));
    if n = 0 or p_resp is null then return 0; end if;
    select count(*) filter (where x in (select jsonb_array_elements_text(p_key))),
           count(*) filter (where x not in (select jsonb_array_elements_text(p_key)))
      into tp, fp from jsonb_array_elements_text(coalesce(p_resp->'selected', '[]')) x;
    return round(p_points * greatest(0, tp - fp) / n, 2);
  elsif p_type = 'headers' then
    select count(*) into n from jsonb_object_keys(coalesce(p_key, '{}'));
    if n = 0 or p_resp is null then return 0; end if;
    select count(*) into ok from jsonb_each_text(p_key) k
      where lower(regexp_replace(coalesce(p_resp->'fields'->>k.key, ''), '\s', '', 'g')) = lower(regexp_replace(k.value, '\s', '', 'g'));
    return round(p_points * ok / n, 2);
  elsif p_type in ('short_answer', 'decode') then
    if p_resp is null then return 0; end if;
    if exists (select 1 from jsonb_array_elements_text(coalesce(p_key->'answers', '[]')) ans
               where _norm(ans, coalesce((p_key->>'case_sensitive')::boolean, false))
                   = _norm(p_resp->>'text', coalesce((p_key->>'case_sensitive')::boolean, false))) then
      return p_points;
    end if;
    return 0;
  elsif p_type = 'terminal' then
    units := coalesce(p_n_obj, 0) + case when p_flag is not null then 1 else 0 end;
    if units = 0 then return 0; end if;
    done := coalesce(cardinality(p_done), 0)
          + case when p_flag is not null and trim(coalesce(p_resp->>'flag', '')) = trim(p_flag) then 1 else 0 end;
    return round(p_points * least(done, units) / units, 2);
  end if;
  return 0;
end; $$;

------------------------------------------------------------
-- Interne : correction et clôture d'une tentative
------------------------------------------------------------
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

-- Compte une infraction ; arrête l'épreuve au seuil. Renvoie la tentative à jour.
create or replace function public._add_violation(p_attempt uuid, p_kind text, p_detail jsonb, p_ip text)
returns attempts language plpgsql security definer set search_path = public as $$
declare a attempts; v_max int; v_scan int;
begin
  select * into a from attempts where id = p_attempt;
  -- Pendant la pause (scan de la pièce au téléphone), rien n'est compté comme infraction
  if a.paused_at is not null then
    perform _log(p_attempt, p_kind, 'warning', coalesce(p_detail, '{}'::jsonb) || '{"pendant_pause": true}'::jsonb, p_ip);
    return a;
  end if;
  perform _log(p_attempt, p_kind, 'violation', p_detail, p_ip);
  update attempts set violation_count = violation_count + 1 where id = p_attempt returning * into a;
  select max_violations, room_scan_after into v_max, v_scan from tests where id = a.test_id;
  -- Seuil atteint : alerte au surveillant, jamais d'arrêt automatique. Une personne
  -- de l'équipe vérifie et décide (CNIL, délib. 2023-058, §38 ; RGPD art. 22).
  if a.violation_count = v_max then
    perform _log(a.id, 'violation_threshold', 'critical', jsonb_build_object('count', a.violation_count, 'max', v_max), p_ip);
    perform _enqueue_webhook('attempt.flagged', jsonb_build_object('attempt_id', a.id, 'test_id', a.test_id,
      'candidate_id', a.candidate_id, 'violation_count', a.violation_count));
  end if;
  -- Scan de la pièce : l'épreuve se met en pause, le chrono est gelé
  if v_scan > 0 and a.violation_count = v_scan then
    update attempts set paused_at = now(), pause_reason = 'room_scan', scan_token_hash = null, scan_token_at = null
      where id = a.id returning * into a;
    perform _log(a.id, 'room_scan_requested', 'warning', jsonb_build_object('count', a.violation_count), p_ip);
  end if;
  return a;
end; $$;

-- Charge la tentative et vérifie la session (jeton httpOnly haché), puis
-- la liaison au poste : navigateur différent = infraction, IP différente =
-- avertissement journalisé. Si le délai est dépassé ou l'épreuve arrêtée,
-- renvoie la tentative avec son nouveau statut : l'appelant doit alors
-- RETOURNER (pas lever d'erreur, sinon la clôture serait annulée).
create or replace function public._load_session(p_user uuid, p_attempt uuid, p_token_hash text, p_ip text, p_ua text)
returns attempts language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  t tests;
begin
  select * into a from attempts where id = p_attempt and candidate_id = p_user for update;
  if a.id is null then raise exception 'attempt_not_found' using errcode = 'P0002'; end if;
  if a.status <> 'in_progress' then return a; end if;
  if a.session_token_hash is null or p_token_hash is null or a.session_token_hash <> p_token_hash then
    raise exception 'session_invalid' using errcode = 'P0001';
  end if;
  select * into t from tests where id = a.test_id;
  if a.paused_at is null and now() > a.deadline_at + make_interval(secs => t.grace_seconds) then
    perform _finalize_attempt(a.id, 'expired', 'deadline');
    select * into a from attempts where id = p_attempt;
    return a;
  end if;
  if a.user_agent is distinct from left(coalesce(p_ua, ''), 500) then
    update attempts set user_agent = left(coalesce(p_ua, ''), 500) where id = a.id;
    a := _add_violation(a.id, 'device_changed',
      jsonb_build_object('from_ua', left(a.user_agent, 200), 'to_ua', left(p_ua, 200)), p_ip);
    if a.status <> 'in_progress' then return a; end if;
  end if;
  if a.client_ip is distinct from p_ip then
    perform _log(a.id, 'ip_changed', 'warning', jsonb_build_object('from', a.client_ip, 'to', p_ip), p_ip);
    update attempts set client_ip = p_ip where id = a.id;
    a.client_ip := p_ip;
  end if;
  return a;
end; $$;

------------------------------------------------------------
-- Cycle d'examen (appelé UNIQUEMENT par le serveur, service_role)
------------------------------------------------------------

-- Prépare l'accès : contrôles d'invitation, de fenêtre, crée la tentative.
-- Épreuve ouverte à ce compte : publiée, ou aperçu d'un admin (invitation preview).
create or replace function public._test_open(t tests, p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select t.is_published or exists (
    select 1 from invites i join profiles p on p.email = i.email
     where i.test_id = t.id and i.preview and p.id = p_user);
$$;

-- Créneau individuel : quand l'inscription porte une date (invites.slot_at), elle remplace la fenêtre
-- de l'épreuve pour ce candidat. Ouverture dix minutes avant, fermeture à la fin du créneau
-- (durée de l'épreuve + temps supplémentaire + quinze minutes d'installation).
create or replace function public._slot_window(t tests, p_user uuid) returns tests
language plpgsql stable security definer set search_path = public as $$
declare v_slot timestamptz; v_extra int; v_email text;
begin
  select lower(email) into v_email from profiles where id = p_user;
  select i.slot_at, i.extra_minutes into v_slot, v_extra from invites i where i.test_id = t.id and i.email = v_email and not i.preview;
  if v_slot is not null then
    v_extra := greatest(coalesce(v_extra, 0), coalesce((select extra_minutes from student_accommodations where email = v_email), 0));
    t.opens_at := v_slot - interval '10 minutes';
    t.closes_at := v_slot + make_interval(mins => t.duration_minutes + v_extra + 15);
  end if;
  return t;
end; $$;

create or replace function public.exam_prepare(p_user uuid, p_test uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  t tests;
  sec test_secrets;
  v_email text;
  inv invites;
  a attempts;
  v_code_required boolean;
begin
  select * into t from tests where id = p_test;
  if t.id is null or not _test_open(t, p_user) then raise exception 'test_not_found' using errcode = 'P0002'; end if;
  t := _slot_window(t, p_user);
  select email into v_email from profiles where id = p_user;
  select * into inv from invites where test_id = p_test and email = lower(v_email);
  if t.invite_only and inv.id is null then raise exception 'not_invited' using errcode = 'P0001'; end if;
  if t.opens_at is not null and now() < t.opens_at then
    return jsonb_build_object('state', 'not_open', 'opens_at', t.opens_at, 'title', t.title);
  end if;

  select * into a from attempts where test_id = p_test and candidate_id = p_user;
  if a.id is null then
    if t.closes_at is not null and now() > t.closes_at then
      return jsonb_build_object('state', 'closed', 'title', t.title);
    end if;
    select * into sec from test_secrets where test_id = p_test;
    v_code_required := inv.id is not null or (not t.invite_only and sec.access_code is not null);
    insert into attempts(test_id, candidate_id, unlocked, identity_status, extra_minutes)
    values (p_test, p_user, not v_code_required,
            case when t.require_id_check then 'pending'::identity_status else 'not_required' end,
            coalesce(inv.extra_minutes, 0))
    returning * into a;
    perform _log(a.id, 'attempt_created', 'info', null, null);
  end if;

  return jsonb_build_object(
    'state', a.status, 'attempt_id', a.id, 'unlocked', a.unlocked,
    'identity_status', a.identity_status, 'title', t.title, 'description', t.description,
    'duration_minutes', t.duration_minutes + a.extra_minutes, 'max_violations', t.max_violations,
    'require_seb', t.require_seb, 'require_webcam', true, 'linear', true,
    'id_verify_before_start', t.id_verify_before_start, 'session_active', a.session_token_hash is not null,
    'allow_resume', t.allow_resume, 'closes_at', t.closes_at);
end; $$;

-- Saisie du code d'accès, avec limitation des essais (5 / 10 min).
create or replace function public.exam_unlock(p_user uuid, p_test uuid, p_code text, p_ip text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  t tests;
  sec test_secrets;
  a attempts;
  inv invites;
  v_email text;
  v_code text := upper(trim(coalesce(p_code, '')));
  v_fails int;
begin
  select * into t from tests where id = p_test;
  if t.id is null or not _test_open(t, p_user) then raise exception 'test_not_found' using errcode = 'P0002'; end if;
  select * into a from attempts where test_id = p_test and candidate_id = p_user for update;
  if a.id is null then raise exception 'attempt_not_found' using errcode = 'P0002'; end if;
  if a.unlocked then return jsonb_build_object('ok', true); end if;

  select count(*) into v_fails from proctor_events
   where attempt_id = a.id and kind = 'unlock_failed' and created_at > now() - interval '10 minutes';
  if v_fails >= 5 then raise exception 'too_many_attempts' using errcode = 'P0001'; end if;
  -- Limite globale par test et par IP (force brute avec plusieurs comptes)
  if p_ip is not null then
    select count(*) into v_fails from proctor_events e join attempts x on x.id = e.attempt_id
     where x.test_id = p_test and e.kind = 'unlock_failed' and e.ip = p_ip
       and e.created_at > now() - interval '10 minutes';
    if v_fails >= 20 then raise exception 'too_many_attempts' using errcode = 'P0001'; end if;
  end if;

  select email into v_email from profiles where id = p_user;
  select * into inv from invites where test_id = p_test and email = lower(v_email) for update;
  select * into sec from test_secrets where test_id = p_test;

  if inv.id is not null then
    if inv.used_by is not null and inv.used_by <> p_user then
      perform _log(a.id, 'unlock_failed', 'warning', '{"reason":"code_already_used"}', p_ip);
      return jsonb_build_object('ok', false, 'error', 'code_already_used');
    end if;
    if _sha256(inv.code) <> _sha256(v_code) then
      perform _log(a.id, 'unlock_failed', 'warning', '{"reason":"wrong_code"}', p_ip);
      return jsonb_build_object('ok', false, 'error', 'wrong_code');
    end if;
    update invites set used_at = coalesce(used_at, now()), used_by = p_user where id = inv.id;
  elsif not t.invite_only and sec.access_code is not null then
    if _sha256(upper(trim(sec.access_code))) <> _sha256(v_code) then
      perform _log(a.id, 'unlock_failed', 'warning', '{"reason":"wrong_code"}', p_ip);
      return jsonb_build_object('ok', false, 'error', 'wrong_code');
    end if;
  end if;

  update attempts set unlocked = true where id = a.id;
  perform _log(a.id, 'unlock_success', 'info', null, p_ip);
  return jsonb_build_object('ok', true);
end; $$;

-- Pièce d'identité + selfie déposés par le serveur dans le bucket privé.
create or replace function public.exam_submit_identity(p_user uuid, p_attempt uuid, p_paths jsonb, p_ip text)
returns void language plpgsql security definer set search_path = public as $$
declare a attempts;
begin
  select * into a from attempts where id = p_attempt and candidate_id = p_user for update;
  if a.id is null then raise exception 'attempt_not_found' using errcode = 'P0002'; end if;
  if a.status <> 'pending' or a.identity_status not in ('pending', 'rejected') then
    raise exception 'identity_not_expected' using errcode = 'P0001';
  end if;
  update attempts set identity_status = 'submitted', identity_paths = p_paths where id = a.id;
  perform _log(a.id, 'identity_submitted', 'info', p_paths, p_ip);
end; $$;

-- Démarrage (ou reprise autorisée) : tirage des questions, chrono serveur,
-- jeton de session unique.
-- Tirage des questions d'un candidat (hors activités pratiques) :
--  - une seule variante par groupe de variantes ;
--  - règles « au moins N questions du domaine X » (tests.draw_rules) servies d'abord ;
--  - complément au hasard jusqu'à draw_count ;
--  - difficulté équilibrée si demandé : facile, moyen et difficile alternent.
create or replace function public._draw_questions(t tests)
returns uuid[] language plpgsql volatile security definer set search_path = public as $$
declare
  v uuid[] := '{}';
  r jsonb;
  v_bal boolean := coalesce((t.draw_rules->>'balance')::boolean, false);
  v_n int;
begin
  create temporary table if not exists _pool (id uuid, domain text, diff text, rnd float8) on commit drop;
  truncate _pool;
  insert into _pool
  select id, domain, coalesce(difficulty, 'moyen'), random() from (
    select distinct on (coalesce(variant_group, id::text)) id, domain, difficulty, type
    from questions where test_id = t.id
    order by coalesce(variant_group, id::text), random()) p
  where t.activity_minutes is null or p.type in ('mcq_single', 'mcq_multi', 'long_text', 'short_answer');

  for r in select * from jsonb_array_elements(coalesce(t.draw_rules->'domains', '[]'::jsonb)) loop
    v_n := greatest(0, coalesce((r->>'min')::int, 0));
    if v_n > 0 then
      v := v || coalesce((select array_agg(id) from (
        select id from _pool where lower(coalesce(domain, '')) = lower(r->>'domain') and not (id = any(v))
        order by case when v_bal then row_number() over (partition by diff order by rnd) else 0 end, rnd
        limit v_n) x), '{}');
    end if;
  end loop;

  v_n := coalesce(t.draw_count, 100000) - coalesce(array_length(v, 1), 0);
  if v_n > 0 then
    v := v || coalesce((select array_agg(id) from (
      select id from _pool where not (id = any(v))
      order by case when v_bal then row_number() over (partition by diff order by rnd) else 0 end, rnd
      limit v_n) x), '{}');
  end if;
  return case when array_length(v, 1) is null then null else v end;
end; $$;
revoke all on function public._draw_questions(tests) from public, anon, authenticated;

create or replace function public.exam_begin(p_user uuid, p_attempt uuid, p_new_token_hash text,
                                             p_prev_token_hash text, p_ip text, p_ua text, p_nonce_hash text,
                                             p_notice boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  t tests;
  v_order uuid[];
  v_act int := 0;
  v_opts jsonb := '{}'::jsonb;
  v_one jsonb;
  q record;
  v_questions jsonb;
  v_answers jsonb;
  v_token text;
begin
  select * into a from attempts where id = p_attempt and candidate_id = p_user for update;
  if a.id is null then raise exception 'attempt_not_found' using errcode = 'P0002'; end if;
  select * into t from tests where id = a.test_id;
  if not _test_open(t, p_user) then raise exception 'test_not_found' using errcode = 'P0002'; end if;
  t := _slot_window(t, p_user);
  if not a.unlocked then raise exception 'locked' using errcode = 'P0001'; end if;
  if a.identity_status in ('pending', 'rejected')
     or (t.id_verify_before_start and a.identity_status = 'submitted' and a.status = 'pending') then
    raise exception 'identity_required' using errcode = 'P0001';
  end if;
  if p_new_token_hash is null or length(p_new_token_hash) <> 64 then raise exception 'bad_token' using errcode = 'P0001'; end if;

  if a.status = 'pending' then
    if t.closes_at is not null and now() > t.closes_at then raise exception 'test_closed' using errcode = 'P0001'; end if;
    -- Notice d'information lue avant de commencer (case à cocher)
    if not coalesce(p_notice, false) then raise exception 'notice_required' using errcode = 'P0001'; end if;
    if t.opens_at is not null and now() < t.opens_at then raise exception 'test_not_open' using errcode = 'P0001'; end if;

    -- Tiers-temps fixé sur l'invitation après la création de la tentative
    a.extra_minutes := greatest(a.extra_minutes, coalesce((select i.extra_minutes from invites i
      join profiles p on p.email = i.email where i.test_id = t.id and p.id = p_user), 0),
      -- Tiers-temps de l'étudiant, valable pour toutes ses épreuves
      coalesce((select sa.extra_minutes from student_accommodations sa join profiles p on lower(p.email) = sa.email where p.id = p_user), 0));
    -- 1. une variante tirée au hasard par groupe ; 2. tirage (règles par domaine, difficulté équilibrée) ; 3. ordre
    v_order := _draw_questions(t);
    -- Activités pratiques : tirées au hasard, de types variés d'abord, sans dépasser activity_minutes.
    if t.activity_minutes is not null then
      for q in
        select x.id, x.secs from (
          select p.id, coalesce(p.time_limit_s, qe.time_limit_s, 480) as secs,
                 row_number() over (partition by p.type order by random()) as rk, random() as r
          from (select distinct on (coalesce(variant_group, id::text)) id, type, time_limit_s
                  from questions where test_id = t.id
                  order by coalesce(variant_group, id::text), random()) p
          left join question_externals qe on qe.question_id = p.id
          where p.type not in ('mcq_single', 'mcq_multi', 'long_text', 'short_answer')) x
        order by x.rk, x.r
      loop
        if v_act + q.secs <= t.activity_minutes * 60 then
          v_order := coalesce(v_order, '{}') || q.id;
          v_act := v_act + q.secs;
        end if;
      end loop;
    end if;
    if t.shuffle_questions then
      select array_agg(id order by random()) into v_order from questions where id = any(v_order);
    else
      select array_agg(id order by position, id) into v_order from questions where id = any(v_order);
    end if;
    if v_order is null then raise exception 'no_questions' using errcode = 'P0001'; end if;

    for q in select q3.id, q3.type, q3.options, k3.correct from questions q3
             left join answer_keys k3 on k3.question_id = q3.id
             where q3.id = any(v_order) and q3.options is not null
               and q3.type in ('mcq_single', 'mcq_multi', 'ordering', 'matching') loop
      if q.type = 'ordering' then
        -- Toujours mélangé, et jamais servi dans l'ordre correct.
        for i in 1..6 loop
          select jsonb_agg(o->>'id' order by random()) into v_one from jsonb_array_elements(q.options) o;
          exit when v_one is distinct from q.correct or jsonb_array_length(q.options) < 2;
        end loop;
      elsif q.type = 'matching' then
        select jsonb_agg(o->>'id' order by random()) into v_one from jsonb_array_elements(q.options->'right') o;
      else
        select jsonb_agg(o->>'id' order by case when t.shuffle_options then random() else ord end) into v_one
        from jsonb_array_elements(q.options) with ordinality as x(o, ord);
      end if;
      v_opts := v_opts || jsonb_build_object(q.id::text, v_one);
    end loop;

    update attempts set status = 'in_progress', started_at = now(),
      deadline_at = case when t.closes_at is null
                         then now() + make_interval(mins => t.duration_minutes + a.extra_minutes)
                         else least(now() + make_interval(mins => t.duration_minutes + a.extra_minutes), t.closes_at) end,
      question_order = v_order, option_orders = v_opts, extra_minutes = a.extra_minutes,
      session_token_hash = p_new_token_hash, session_started_at = now(), last_seen_at = now(),
      client_ip = p_ip, user_agent = left(coalesce(p_ua, ''), 500)
    where id = a.id returning * into a;
    v_token := 'new';
    update attempts set notice_ack_at = now() where id = a.id;
    perform _log(a.id, 'exam_started', 'info', jsonb_build_object('ua', left(p_ua, 300), 'notice_acknowledged', true), p_ip);
    a := _place_question(a.id);

  elsif a.status = 'in_progress' then
    if now() > a.deadline_at + make_interval(secs => t.grace_seconds) then
      perform _finalize_attempt(a.id, 'expired', 'deadline');
      return jsonb_build_object('status', 'expired');
    end if;
    if p_prev_token_hash is not null and a.session_token_hash = p_prev_token_hash then
      -- Même navigateur qui recharge la page : on garde la session, avec les
      -- mêmes contrôles de poste que pour toute autre action.
      a := _load_session(p_user, p_attempt, p_prev_token_hash, p_ip, p_ua);
      if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
      perform _log(a.id, 'session_reloaded', 'warning', null, p_ip);
      if (select count(*) from proctor_events where attempt_id = a.id and kind = 'session_reloaded') > 3 then
        a := _add_violation(a.id, 'excessive_reloads', null, p_ip);
        if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
      end if;
      v_token := 'keep';
    elsif a.resume_allowed or t.allow_resume then
      update attempts set session_token_hash = p_new_token_hash, session_started_at = now(), resume_allowed = false,
        last_seen_at = now(), client_ip = p_ip, user_agent = left(coalesce(p_ua, ''), 500)
      where id = a.id returning * into a;
      v_token := 'new';
      perform _log(a.id, 'session_resumed', 'warning',
                   jsonb_build_object('ua', left(p_ua, 300)), p_ip);
    else
      perform _log(a.id, 'concurrent_session_blocked', 'violation',
                   jsonb_build_object('ua', left(p_ua, 300)), p_ip);
      raise exception 'session_locked' using errcode = 'P0001';
    end if;
  else
    return jsonb_build_object('status', a.status);
  end if;

  if p_nonce_hash is null or length(p_nonce_hash) <> 64 then raise exception 'bad_token' using errcode = 'P0001'; end if;
  update attempts set recent_nonce_hashes = (array_remove(array[request_nonce_hash], null) || recent_nonce_hashes)[1:3],
                      request_nonce_hash = p_nonce_hash where id = a.id;

  select jsonb_agg(jsonb_build_object(
      'id', q2.id, 'type', q2.type, 'prompt', q2.prompt, 'points', q2.points, 'image_url', q2.image_url,
      'terminal', (select jsonb_build_object(
          'cwd', coalesce(ts.state->>'cwd', qt.scenario->>'home', '/home/' || coalesce(qt.scenario->>'user', 'candidat')),
          'prompt', coalesce(qt.scenario->>'user', 'candidat') || '@' || coalesce(qt.scenario->>'hostname', 'lab') || ':~$',
          'motd', qt.scenario->>'motd',
          'has_flag', qt.flag is not null,
          'objectives', (select coalesce(jsonb_agg(jsonb_build_object('id', o->>'id', 'title', o->>'title',
                                 'done', (o->>'id') = any(coalesce(ts.done_ids, '{}')))), '[]'::jsonb)
                         from jsonb_array_elements(coalesce(qt.scenario->'objectives', '[]'::jsonb)) o))
        from question_terminals qt
        left join terminal_states ts on ts.attempt_id = a.id and ts.question_id = qt.question_id
        where qt.question_id = q2.id and q2.type = 'terminal'),
      'external', (select jsonb_build_object('tool', qe.tool, 'label', qe.label, 'time_limit_s', qe.time_limit_s,
                          'started', es.id is not null, 'completed', coalesce(es.completed, false))
        from question_externals qe
        left join external_sessions es on es.attempt_id = a.id and es.question_id = qe.question_id
        where qe.question_id = q2.id and q2.type = 'external'),
      'options', case
        when q2.type in ('mcq_single', 'mcq_multi', 'ordering') then
          (select jsonb_agg(o order by array_position(
             array(select jsonb_array_elements_text(a.option_orders->(q2.id::text))), o->>'id'))
           from jsonb_array_elements(q2.options) o)
        when q2.type = 'matching' then
          jsonb_build_object('left', q2.options->'left', 'right',
            (select jsonb_agg(o order by array_position(
               array(select jsonb_array_elements_text(a.option_orders->(q2.id::text))), o->>'id'))
             from jsonb_array_elements(q2.options->'right') o))
        when q2.type in ('hotspot', 'short_answer', 'sql', 'decode', 'password', 'blocks', 'headers', 'subnet', 'netpuzzle', 'sokoban', 'robot', 'adsim', 'tickets', 'feed', 'evtx', 'bash', 'sim') then q2.options
        else null end)
    order by array_position(a.question_order, q2.id))
  into v_questions from questions q2 where q2.id = any(a.question_order);

  select coalesce(jsonb_object_agg(question_id::text, response), '{}'::jsonb)
  into v_answers from answers where attempt_id = a.id;

  return jsonb_build_object('status', 'in_progress', 'token', v_token, 'attempt_id', a.id, 'deadline_at', a.deadline_at, 'server_now', now(),
    'questions', v_questions, 'answers', v_answers,
    'linear', true, 'current_index', a.current_index,
    'timing', t.timing, 'q_deadline_at', a.q_deadline_at,
    'violation_count', a.violation_count, 'max_violations', t.max_violations);
end; $$;

-- Battement de cœur (toutes les ~10 s) : présence, IP, navigateur, chrono.
create or replace function public.exam_heartbeat(p_user uuid, p_attempt uuid, p_token_hash text, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  t tests;
  v_gap numeric;
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  select * into t from tests where id = a.test_id;
  v_gap := extract(epoch from now() - a.last_seen_at);
  if v_gap > 45 then
    perform _log(a.id, 'connection_gap', 'warning', jsonb_build_object('seconds', round(v_gap)), p_ip);
  end if;
  -- Plus d'exigence de photos régulières : les photos ne sont prises que lors d'une anomalie.
  update attempts set last_seen_at = now() where id = a.id;
  return jsonb_build_object('status', a.status, 'deadline_at', a.deadline_at, 'server_now', now(),
    'violation_count', a.violation_count, 'max_violations', t.max_violations);
end; $$;

-- Navigation linéaire : seule la question courante peut recevoir une réponse
-- ou des commandes ; on ne revient jamais en arrière.
create or replace function public._check_linear(a attempts, p_question uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if a.paused_at is not null then raise exception 'exam_paused' using errcode = 'P0001'; end if;
  -- Toujours actif : question par question pour toutes les épreuves
  if array_position(a.question_order, p_question) is distinct from a.current_index + 1 then
    raise exception 'question_locked' using errcode = 'P0001';
  end if;
  -- Temps par question : 3 s de marge réseau, puis plus rien n'est accepté sur cette question
  if a.q_deadline_at is not null and now() > a.q_deadline_at + interval '3 seconds' then
    raise exception 'question_time_over' using errcode = 'P0001';
  end if;
end; $$;

-- Temps alloué à une question (secondes), tiers-temps compris (au prorata).
create or replace function public._q_time(t tests, a attempts, p_question uuid)
returns int language sql stable security definer set search_path = public as $$
  select ceil(coalesce(q.time_limit_s, qe.time_limit_s, t.question_time_s)
              * case when t.duration_minutes > 0 then (t.duration_minutes + a.extra_minutes)::numeric / t.duration_minutes else 1 end)::int
  from questions q left join question_externals qe on qe.question_id = q.id
  where q.id = p_question;
$$;

-- Démarre le chrono de la question courante. En temps par question, la fin
-- de l'épreuve = fin de cette question + temps des questions suivantes.
create or replace function public._place_question(p_attempt uuid)
returns attempts language plpgsql security definer set search_path = public as $$
declare a attempts; t tests; v_q int; v_rest int;
begin
  select * into a from attempts where id = p_attempt for update;
  select * into t from tests where id = a.test_id;
  t := _slot_window(t, a.candidate_id);
  if t.timing <> 'question' then
    update attempts set q_started_at = now(), q_deadline_at = null where id = a.id returning * into a;
    return a;
  end if;
  v_q := _q_time(t, a, a.question_order[a.current_index + 1]);
  select coalesce(sum(_q_time(t, a, x)), 0) into v_rest
    from unnest(a.question_order[a.current_index + 2 :]) x;
  update attempts set q_started_at = now(), q_deadline_at = now() + make_interval(secs => v_q),
    deadline_at = case when t.closes_at is null then now() + make_interval(secs => v_q + v_rest)
                       else least(now() + make_interval(secs => v_q + v_rest), t.closes_at) end
  where id = a.id returning * into a;
  return a;
end; $$;

-- Réponses anormalement rapides : une réponse donnée en moins de fast_answer_s
-- secondes allonge la série ; à 3 de suite, une alerte (jamais une infraction).
create or replace function public._fast_answer_check(a attempts)
returns void language plpgsql security definer set search_path = public as $$
declare t tests; v_spent numeric; v_answered boolean; v_streak int;
begin
  select * into t from tests where id = a.test_id;
  if t.fast_answer_s = 0 or a.q_started_at is null then return; end if;
  v_spent := extract(epoch from now() - a.q_started_at);
  select exists (select 1 from answers where attempt_id = a.id and question_id = a.question_order[a.current_index + 1]
                   and response is not null and response <> '{}'::jsonb) into v_answered;
  v_streak := case when v_answered and v_spent < t.fast_answer_s then a.fast_streak + 1 else 0 end;
  update attempts set fast_streak = v_streak where id = a.id;
  if v_streak > 0 and v_streak % 3 = 0 then
    perform _log(a.id, 'fast_answers', 'warning',
                 jsonb_build_object('count', v_streak, 'seconds', round(v_spent, 1), 'index', a.current_index + 1), null);
  end if;
end; $$;

create or replace function public.exam_next(p_user uuid, p_attempt uuid, p_token_hash text,
                                            p_from int, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a attempts;
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  -- Idempotent : rejouer « suivante » depuis la même question n'avance qu'une fois
  if p_from = a.current_index and a.current_index < cardinality(a.question_order) - 1 then
    perform _fast_answer_check(a);
    update attempts set current_index = current_index + 1 where id = a.id returning * into a;
    perform _log(a.id, 'question_validated', 'info', jsonb_build_object('index', p_from + 1), p_ip);
    a := _place_question(a.id);
  end if;
  return jsonb_build_object('status', 'in_progress', 'current_index', a.current_index,
    'q_deadline_at', a.q_deadline_at, 'deadline_at', a.deadline_at, 'server_now', now());
end; $$;

-- Enregistrement d'une réponse (forme validée, hors délai refusé).
create or replace function public.exam_save_answer(p_user uuid, p_attempt uuid, p_token_hash text,
                                                   p_question uuid, p_response jsonb, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  q questions;
  v_sel jsonb;
  v_allowed text[];
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  if now() > a.deadline_at then raise exception 'time_over' using errcode = 'P0001'; end if;
  if not (p_question = any(a.question_order)) then raise exception 'bad_question' using errcode = 'P0001'; end if;
  perform _check_linear(a, p_question);
  select * into q from questions where id = p_question;

  if q.type = 'long_text' then
    if jsonb_typeof(p_response->'text') <> 'string' or length(p_response->>'text') > 20000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('text', p_response->>'text');
  elsif q.type = 'terminal' then
    if jsonb_typeof(p_response->'flag') <> 'string' or length(p_response->>'flag') > 200 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('flag', p_response->>'flag');
  elsif q.type = 'short_answer' then
    if jsonb_typeof(p_response->'text') <> 'string' or length(p_response->>'text') > 500 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('text', p_response->>'text');
  elsif q.type = 'ordering' then
    v_sel := p_response->'order';
    if jsonb_typeof(v_sel) <> 'array'
       or jsonb_array_length(v_sel) <> jsonb_array_length(q.options)
       or (select count(distinct x) from jsonb_array_elements_text(v_sel) x) <> jsonb_array_length(q.options)
       or exists (select 1 from jsonb_array_elements(v_sel) x where jsonb_typeof(x) <> 'string'
                  or (x #>> '{}') not in (select o->>'id' from jsonb_array_elements(q.options) o)) then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('order', v_sel);
  elsif q.type = 'matching' then
    v_sel := p_response->'pairs';
    if jsonb_typeof(v_sel) <> 'object'
       or exists (select 1 from jsonb_each(v_sel) e
                  where e.key not in (select o->>'id' from jsonb_array_elements(q.options->'left') o)
                     or jsonb_typeof(e.value) <> 'string'
                     or (e.value #>> '{}') not in (select o->>'id' from jsonb_array_elements(q.options->'right') o)) then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('pairs', v_sel);
  elsif q.type = 'hotspot' then
    v_sel := p_response->'selected';
    if jsonb_typeof(v_sel) <> 'array'
       or exists (select 1 from jsonb_array_elements(v_sel) x where jsonb_typeof(x) <> 'string'
                  or (x #>> '{}') not in (select o->>'id' from jsonb_array_elements(q.options->'segments') o))
       or (not coalesce((q.options->>'multi')::boolean, true) and jsonb_array_length(v_sel) > 1) then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('selected',
      (select coalesce(jsonb_agg(distinct x), '[]'::jsonb) from jsonb_array_elements(v_sel) x));
  elsif q.type = 'sql' then
    if coalesce(jsonb_typeof(p_response->'query'), '') <> 'string' or length(p_response->>'query') > 4000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('query', p_response->>'query');
  elsif q.type = 'decode' then
    if coalesce(jsonb_typeof(p_response->'text'), '') <> 'string' or length(p_response->>'text') > 500
       or (p_response ? 'recipe' and (jsonb_typeof(p_response->'recipe') <> 'array' or length((p_response->'recipe')::text) > 4000)) then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('text', p_response->>'text', 'recipe', coalesce(p_response->'recipe', '[]'::jsonb));
  elsif q.type = 'password' then
    if q.options->>'mode' = 'rank' then
      v_sel := p_response->'order';
      if coalesce(jsonb_typeof(v_sel), '') <> 'array' or jsonb_array_length(v_sel) <> jsonb_array_length(q.options->'items')
         or (select count(distinct x) from jsonb_array_elements_text(v_sel) x) <> jsonb_array_length(q.options->'items')
         or exists (select 1 from jsonb_array_elements(v_sel) x where jsonb_typeof(x) <> 'string'
                    or (x #>> '{}') not in (select o->>'id' from jsonb_array_elements(q.options->'items') o)) then
        raise exception 'bad_response' using errcode = 'P0001';
      end if;
      p_response := jsonb_build_object('order', v_sel);
    else
      if coalesce(jsonb_typeof(p_response->'text'), '') <> 'string' or length(p_response->>'text') > 128 then
        raise exception 'bad_response' using errcode = 'P0001';
      end if;
      p_response := jsonb_build_object('text', p_response->>'text');
    end if;
  elsif q.type in ('headers', 'subnet') then
    if (coalesce(jsonb_typeof(p_response->'fields'), '') <> 'object' and coalesce(jsonb_typeof(p_response->'subnets'), '') <> 'object')
       or length(p_response::text) > 3000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := case when p_response ? 'subnets' and q.type = 'subnet' then jsonb_build_object('subnets', p_response->'subnets')
                       else jsonb_build_object('fields', p_response->'fields') end;
  elsif q.type = 'sokoban' then
    if coalesce(jsonb_typeof(p_response->'moves'), '') <> 'array' or jsonb_array_length(p_response->'moves') > 6
       or exists (select 1 from jsonb_array_elements(p_response->'moves') x where jsonb_typeof(x) <> 'string' or length(x #>> '{}') > 2000) then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('moves', p_response->'moves',
      'undos', least(100000, greatest(0, coalesce((p_response->>'undos')::int, 0))),
      'restarts', least(100000, greatest(0, coalesce((p_response->>'restarts')::int, 0))),
      'ms', least(86400000, greatest(0, coalesce((p_response->>'ms')::bigint, 0))));
  elsif q.type = 'robot' then
    if coalesce(jsonb_typeof(p_response->'programs'), '') <> 'array' or jsonb_array_length(p_response->'programs') > 6
       or length((p_response->'programs')::text) > 4000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('programs', p_response->'programs', 'runs', least(100000, greatest(0, coalesce((p_response->>'runs')::int, 0))));
  elsif q.type = 'adsim' then
    if coalesce(jsonb_typeof(p_response->'state'), '') <> 'object' or length(p_response::text) > 60000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('state', p_response->'state', 'done', coalesce(p_response->'done', '[]'::jsonb));
  elsif q.type = 'sim' then
    if coalesce(jsonb_typeof(p_response->'state'), '') <> 'object' or length(p_response::text) > 20000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('state', p_response->'state');
  elsif q.type = 'bash' then
    if coalesce(jsonb_typeof(p_response->'script'), '') <> 'string' or length(p_response->>'script') > 8000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('script', p_response->>'script');
  elsif q.type = 'evtx' then
    if coalesce(jsonb_typeof(p_response->'answers'), '') <> 'object' or length(p_response::text) > 3000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('answers', p_response->'answers');
  elsif q.type = 'feed' then
    if coalesce(jsonb_typeof(p_response->'verdicts'), '') <> 'object' or length(p_response::text) > 8000
       or exists (select 1 from jsonb_each(p_response->'verdicts') e where (e.value #>> '{}') not in ('fiable', 'douteux', 'faux'))
       or (p_response ? 'reasons' and jsonb_typeof(p_response->'reasons') <> 'object')
       or (p_response ? 'reasons' and exists (select 1 from jsonb_each(p_response->'reasons') e where jsonb_typeof(e.value) <> 'array'))
       or (p_response ? 'actions' and jsonb_typeof(p_response->'actions') <> 'object')
       or (p_response ? 'actions' and exists (select 1 from jsonb_each(p_response->'actions') e where jsonb_typeof(e.value) <> 'array'
             or exists (select 1 from jsonb_array_elements(e.value) x where (x #>> '{}') not in ('like', 'share', 'report'))))
       or (p_response ? 'opened' and jsonb_typeof(p_response->'opened') <> 'array') then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('verdicts', p_response->'verdicts', 'reasons', coalesce(p_response->'reasons', '{}'::jsonb),
                                     'actions', coalesce(p_response->'actions', '{}'::jsonb), 'opened', coalesce(p_response->'opened', '[]'::jsonb));
  elsif q.type = 'tickets' then
    if coalesce(jsonb_typeof(p_response->'tickets'), '') <> 'object' or length(p_response::text) > 6000 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('tickets', p_response->'tickets');
  elsif q.type = 'netpuzzle' then
    if coalesce(jsonb_typeof(p_response->'rot'), '') <> 'array' or jsonb_array_length(p_response->'rot') > 81
       or exists (select 1 from jsonb_array_elements(p_response->'rot') x where jsonb_typeof(x) <> 'number') then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('rot', p_response->'rot',
      'moves', least(100000, greatest(0, coalesce((p_response->>'moves')::int, 0))),
      'ms', least(86400000, greatest(0, coalesce((p_response->>'ms')::bigint, 0))));
  elsif q.type = 'blocks' then
    if coalesce(jsonb_typeof(p_response->'program'), '') <> 'object' or length((p_response->'program')::text) > 20000
       or (p_response ? 'state' and length((p_response->'state')::text) > 60000) then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('program', p_response->'program', 'state', p_response->'state');
  elsif q.type in ('mcq_single', 'mcq_multi') then
    v_sel := p_response->'selected';
    if jsonb_typeof(v_sel) <> 'array' then raise exception 'bad_response' using errcode = 'P0001'; end if;
    select array_agg(o->>'id') into v_allowed from jsonb_array_elements(q.options) o;
    if exists (select 1 from jsonb_array_elements(v_sel) x
               where jsonb_typeof(x) <> 'string' or not ((x #>> '{}') = any(v_allowed))) then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    if q.type = 'mcq_single' and jsonb_array_length(v_sel) > 1 then
      raise exception 'bad_response' using errcode = 'P0001';
    end if;
    p_response := jsonb_build_object('selected',
      (select coalesce(jsonb_agg(distinct x), '[]'::jsonb) from jsonb_array_elements(v_sel) x));
  else
    raise exception 'bad_question' using errcode = 'P0001';
  end if;

  insert into answers(attempt_id, question_id, response, updated_at)
  values (a.id, p_question, p_response, now())
  on conflict (attempt_id, question_id) do update set response = excluded.response, auto_score = null, updated_at = now();
  if q.type in ('sql', 'password', 'blocks', 'subnet', 'netpuzzle', 'sokoban', 'robot', 'adsim', 'tickets', 'feed', 'evtx', 'bash', 'sim') then
    return jsonb_build_object('status', 'in_progress', 'saved', true, 'auto', true, 'response', p_response);
  end if;
  return jsonb_build_object('status', 'in_progress', 'saved', true);
end; $$;

-- Signalement d'un événement par le client. La gravité et le compteur
-- d'infractions sont décidés ICI, pas par le navigateur.
create or replace function public.exam_log_event(p_user uuid, p_attempt uuid, p_token_hash text,
                                                 p_kind text, p_detail jsonb, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  t tests;
  v_sev text;
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  select * into t from tests where id = a.test_id;
  v_sev := case p_kind
    when 'fullscreen_exit' then 'violation'
    when 'tab_hidden' then 'violation'
    when 'window_blur' then 'violation'
    when 'multiple_screens' then 'violation'
    when 'devtools_open' then 'violation'
    -- Caméra refusée ou coupée : le candidat continue, le surveillant est alerté
    when 'camera_off' then 'warning'
    when 'camera_refused' then 'warning'
    when 'no_face' then 'warning'
    when 'multiple_faces' then 'warning'
    when 'camera_covered' then 'warning'
    when 'camera_frozen' then 'warning'
    when 'other_person' then 'warning'
    when 'phone_detected' then 'warning'
    when 'fullscreen_return' then 'info'
    when 'copy_blocked' then 'warning'
    when 'paste_blocked' then 'warning'
    when 'cut_blocked' then 'warning'
    when 'shortcut_blocked' then 'warning'
    when 'print_attempt' then 'violation'
    when 'mouse_left' then 'info'
    when 'resize' then 'info'
    else null end;
  if v_sev is null then raise exception 'unknown_event' using errcode = 'P0001'; end if;
  if p_detail is not null and length(p_detail::text) > 2000 then p_detail := '{"truncated":true}'; end if;

  if v_sev = 'violation' then
    a := _add_violation(a.id, p_kind, p_detail, p_ip);
  else
    perform _log(a.id, p_kind, v_sev, p_detail, p_ip);
  end if;
  return jsonb_build_object('status', a.status, 'violation_count', a.violation_count,
                            'max_violations', t.max_violations);
end; $$;

create or replace function public.exam_add_snapshot(p_user uuid, p_attempt uuid, p_token_hash text,
                                                    p_path text, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a attempts;
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  if p_path not like a.id::text || '/%' then raise exception 'bad_path' using errcode = 'P0001'; end if;
  perform _log(a.id, 'snapshot', 'info', jsonb_build_object('path', p_path), p_ip);
  return jsonb_build_object('status', 'in_progress');
end; $$;

create or replace function public.exam_submit(p_user uuid, p_attempt uuid, p_token_hash text, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a attempts;
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then
    return jsonb_build_object('status', a.status, 'receipt', case when a.submitted_at is not null then _receipt(a.id) end);
  end if;
  if a.paused_at is not null then raise exception 'exam_paused' using errcode = 'P0001'; end if;
  perform _finalize_attempt(a.id, 'submitted', 'candidate');
  return jsonb_build_object('status', 'submitted', 'receipt', _receipt(a.id));
end; $$;

-- Jeton de requête tournant : chaque appel d'examen présente le jeton reçu
-- à l'appel précédent et en reçoit un nouveau. Une copie de session
-- utilisée en parallèle désynchronise la chaîne : infraction et session
-- coupée (le surveillant doit autoriser la reprise). Le jeton précédent est
-- toléré une fois (réponse perdue sur un réseau instable).
create or replace function public.exam_rotate_nonce(p_user uuid, p_attempt uuid, p_token_hash text,
                                                    p_nonce_hash text, p_next_hash text, p_ip text)
returns text language plpgsql security definer set search_path = public as $$
declare a attempts;
begin
  select * into a from attempts where id = p_attempt and candidate_id = p_user for update;
  if a.id is null then return 'attempt_not_found'; end if;
  if a.status <> 'in_progress' then return 'closed'; end if;
  if a.session_token_hash is null or a.session_token_hash is distinct from p_token_hash then return 'session_invalid'; end if;
  if p_next_hash is null or length(p_next_hash) <> 64 then return 'bad_token'; end if;
  -- Accepte le jeton courant ou l'un des 3 précédents (réponses perdues sur
  -- un réseau instable, requête en vol pendant un rechargement).
  if p_nonce_hash is not null and (p_nonce_hash = a.request_nonce_hash or p_nonce_hash = any(a.recent_nonce_hashes)) then
    update attempts set recent_nonce_hashes = (array_remove(array[a.request_nonce_hash], null) || array_remove(a.recent_nonce_hashes, p_nonce_hash))[1:3],
                        request_nonce_hash = p_next_hash where id = a.id;
    return 'ok';
  end if;
  -- Jeton inconnu : utilisation parallèle d'une session copiée. Session coupée,
  -- reprise uniquement sur autorisation du surveillant (resume_allowed).
  a := _add_violation(a.id, 'request_replay', jsonb_build_object('reason', 'nonce_mismatch'), p_ip);
  update attempts set session_token_hash = null, request_nonce_hash = null, recent_nonce_hashes = '{}', resume_allowed = false where id = a.id;
  perform _log(a.id, 'session_killed', 'critical', '{"reason":"parallel_use_suspected"}', p_ip);
  return 'session_killed';
end; $$;

-- Terminal : renvoie le scénario d'une question terminal au serveur (jamais
-- au navigateur) après les contrôles de session ; limite à 30 commandes / 15 s.
create or replace function public.exam_terminal_scenario(p_user uuid, p_attempt uuid, p_token_hash text,
                                                         p_question uuid, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  v_scn jsonb;
  v_n int;
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  if now() > a.deadline_at then raise exception 'time_over' using errcode = 'P0001'; end if;
  if not (p_question = any(a.question_order)) then raise exception 'bad_question' using errcode = 'P0001'; end if;
  perform _check_linear(a, p_question);
  select scenario into v_scn from question_terminals qt join questions q on q.id = qt.question_id
   where qt.question_id = p_question and q.type = 'terminal';
  if v_scn is null then raise exception 'bad_question' using errcode = 'P0001'; end if;
  select count(*) into v_n from terminal_history where attempt_id = a.id and created_at > now() - interval '15 seconds';
  if v_n >= 30 then raise exception 'too_many_attempts' using errcode = 'P0001'; end if;
  return jsonb_build_object('status', 'in_progress', 'scenario', v_scn,
    'state', (select state from terminal_states where attempt_id = a.id and question_id = p_question));
end; $$;

create or replace function public.exam_terminal_log(p_attempt uuid, p_question uuid, p_cwd text, p_cmd text)
returns void language sql security definer set search_path = public as $$
  insert into terminal_history(attempt_id, question_id, cwd, command) values (p_attempt, p_question, left(p_cwd, 300), left(p_cmd, 500));
$$;

-- Enregistre l'état de la machine après une commande (appelé par le serveur
-- uniquement, après exam_terminal_scenario qui a vérifié la session).
create or replace function public.exam_terminal_save(p_attempt uuid, p_question uuid, p_state jsonb,
                                                     p_done text[], p_total int)
returns void language plpgsql security definer set search_path = public as $$
begin
  if length(p_state::text) > 1500000 then raise exception 'state_too_large' using errcode = 'P0001'; end if;
  if not exists (select 1 from attempts where id = p_attempt and status = 'in_progress') then return; end if;
  insert into terminal_states(attempt_id, question_id, state, done_ids, total, updated_at)
  values (p_attempt, p_question, p_state, coalesce(p_done, '{}'), coalesce(p_total, 0), now())
  on conflict (attempt_id, question_id) do update
    set state = excluded.state, done_ids = excluded.done_ids, total = excluded.total, updated_at = now();
end; $$;

-- Exercice externe : ouvre (ou rouvre) la session de l'exercice pour la
-- question courante, après les contrôles de session de l'épreuve. Renvoie
-- le scénario sans corrigé ; le serveur en fait un jeton signé pour l'outil.
create or replace function public.exam_external_launch(p_user uuid, p_attempt uuid, p_token_hash text,
                                                       p_question uuid, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  qe question_externals;
  es external_sessions;
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  if now() > a.deadline_at then raise exception 'time_over' using errcode = 'P0001'; end if;
  if not (p_question = any(a.question_order)) then raise exception 'bad_question' using errcode = 'P0001'; end if;
  perform _check_linear(a, p_question);
  select qx.* into qe from question_externals qx join questions q on q.id = qx.question_id
   where qx.question_id = p_question and q.type = 'external';
  if qe.question_id is null then raise exception 'bad_question' using errcode = 'P0001'; end if;

  select * into es from external_sessions where attempt_id = a.id and question_id = p_question;
  if es.id is null then
    insert into external_sessions(attempt_id, question_id, tool, nonce, deadline_at)
    values (a.id, p_question, qe.tool, replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
            least(a.deadline_at, now() + make_interval(secs => coalesce(qe.time_limit_s, 86400))))
    returning * into es;
    perform _log(a.id, 'external_launch', 'info', jsonb_build_object('question_id', p_question, 'tool', qe.tool), p_ip);
  end if;
  return jsonb_build_object('status', 'in_progress', 'session_id', es.id, 'nonce', es.nonce, 'tool', es.tool,
    'scenario', qe.scenario, 'deadline_at', es.deadline_at, 'completed', es.completed);
end; $$;

-- Lecture d'une session d'exercice par le serveur (appelée après vérification
-- de la signature du jeton). Renvoie aussi le corrigé, pour la correction
-- faite par la plateforme : jamais à transmettre au navigateur.
create or replace function public.external_session(p_session uuid, p_nonce text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare es external_sessions; qe question_externals; v_status attempt_status;
begin
  select * into es from external_sessions where id = p_session;
  if es.id is null or p_nonce is null or es.nonce <> p_nonce then raise exception 'session_invalid' using errcode = 'P0001'; end if;
  select * into qe from question_externals where question_id = es.question_id;
  select status into v_status from attempts where id = es.attempt_id;
  return jsonb_build_object('session_id', es.id, 'tool', es.tool, 'scenario', qe.scenario, 'answer_key', qe.answer_key,
    'deadline_at', es.deadline_at, 'completed', es.completed, 'final', es.final, 'last_seq', es.last_seq,
    'open', v_status = 'in_progress' and not es.final and now() <= es.deadline_at + interval '2 minutes');
end; $$;

-- Enregistre le résultat d'un exercice externe. Refusé si la tentative est
-- close, si le délai de l'exercice est dépassé (2 min de marge réseau), ou si
-- seq n'est pas strictement croissant (pas de rejeu d'un ancien envoi).
create or replace function public.external_record(p_session uuid, p_nonce text, p_tool text, p_seq bigint,
                                                  p_ratio numeric, p_raw numeric, p_max numeric,
                                                  p_details jsonb, p_completed boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare es external_sessions; v_status attempt_status;
begin
  select * into es from external_sessions where id = p_session for update;
  if es.id is null or p_nonce is null or es.nonce <> p_nonce or es.tool <> p_tool then
    raise exception 'session_invalid' using errcode = 'P0001';
  end if;
  select status into v_status from attempts where id = es.attempt_id;
  if v_status <> 'in_progress' or es.final then raise exception 'closed' using errcode = 'P0001'; end if;
  if now() > es.deadline_at + interval '2 minutes' then raise exception 'time_over' using errcode = 'P0001'; end if;
  if p_seq is null or p_seq <= es.last_seq then raise exception 'replay' using errcode = 'P0001'; end if;
  if p_ratio is null or p_ratio < 0 or p_ratio > 1 then raise exception 'bad_response' using errcode = 'P0001'; end if;
  if p_details is not null and length(p_details::text) > 200000 then raise exception 'bad_response' using errcode = 'P0001'; end if;
  update external_sessions set last_seq = p_seq, score_ratio = p_ratio, raw_score = p_raw, raw_max = p_max,
         details = p_details, completed = completed or coalesce(p_completed, false), updated_at = now()
   where id = es.id;
  if coalesce(p_completed, false) and not es.completed then
    perform _log(es.attempt_id, 'external_completed', 'info',
                 jsonb_build_object('question_id', es.question_id, 'tool', es.tool), null);
  end if;
  return jsonb_build_object('ok', true, 'completed', es.completed or coalesce(p_completed, false));
end; $$;

-- API : enregistre un nonce de requête signée ; faux s'il a déjà servi.
create or replace function public.api_use_nonce(p_key uuid, p_nonce text)
returns boolean language plpgsql security definer set search_path = public as $$
declare v_n int;
begin
  delete from api_nonces where created_at < now() - interval '15 minutes';
  insert into api_nonces(key_id, nonce) values (p_key, p_nonce) on conflict do nothing;
  get diagnostics v_n = row_count;
  return v_n = 1;
end; $$;

-- Clôt les tentatives dont le délai est dépassé (à appeler par le cron).
create or replace function public.expire_overdue_attempts()
returns int language plpgsql security definer set search_path = public as $$
declare r record; n int := 0;
begin
  -- Pause sans scan reçu au bout de 30 minutes : l'épreuve reprend (aucune sanction
  -- automatique) et le surveillant est alerté pour examiner le cas.
  for r in select id from attempts where status = 'in_progress' and paused_at < now() - interval '30 minutes' loop
    perform _resume_attempt(r.id, 'room_scan_missing', null);
  end loop;
  for r in select a.id from attempts a join tests t on t.id = a.test_id
           where a.status = 'in_progress' and a.paused_at is null
             and now() > a.deadline_at + make_interval(secs => t.grace_seconds)
  loop
    perform _finalize_attempt(r.id, 'expired', 'deadline');
    n := n + 1;
  end loop;
  return n;
end; $$;

------------------------------------------------------------
-- Actions du staff (surveillant / admin), via le serveur
------------------------------------------------------------
create or replace function public.staff_action(p_actor uuid, p_attempt uuid, p_action text, p_arg jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  v_min int;
begin
  if not _is_staff_user(p_actor) then raise exception 'forbidden' using errcode = '42501'; end if;
  perform set_config('app.actor', p_actor::text, true);
  perform set_config('app.actor_role', (select role::text from profiles where id = p_actor), true);
  select * into a from attempts where id = p_attempt for update;
  if a.id is null then raise exception 'attempt_not_found' using errcode = 'P0002'; end if;

  if p_action = 'reset_session' then
    update attempts set session_token_hash = null, resume_allowed = true where id = a.id;
    perform _log(a.id, 'staff_reset_session', 'info', jsonb_build_object('by', p_actor), null);
  elsif p_action = 'extend_time' then
    v_min := (p_arg->>'minutes')::int;
    if v_min is null or v_min < 1 or v_min > 600 then raise exception 'bad_minutes' using errcode = 'P0001'; end if;
    update attempts set extra_minutes = extra_minutes + v_min,
      deadline_at = case when deadline_at is null then null else deadline_at + make_interval(mins => v_min) end
      where id = a.id;
    perform _log(a.id, 'staff_extend_time', 'info', jsonb_build_object('by', p_actor, 'minutes', v_min), null);
  elsif p_action = 'terminate' then
    perform _log(a.id, 'staff_terminate', 'critical',
                 jsonb_build_object('by', p_actor, 'reason', left(p_arg->>'reason', 500)), null);
    perform _finalize_attempt(a.id, 'terminated', 'staff');
  elsif p_action = 'review_identity' then
    if a.identity_status not in ('submitted', 'verified', 'rejected') then
      raise exception 'identity_not_submitted' using errcode = 'P0001';
    end if;
    update attempts set identity_status = case when (p_arg->>'ok')::boolean then 'verified' else 'rejected' end::identity_status,
      identity_note = left(p_arg->>'note', 500) where id = a.id;
    perform _log(a.id, 'staff_identity_review', 'info',
                 jsonb_build_object('by', p_actor, 'ok', (p_arg->>'ok')::boolean), null);
    if not (p_arg->>'ok')::boolean and a.status = 'in_progress' then
      perform _finalize_attempt(a.id, 'terminated', 'identity_rejected');
    end if;
  elsif p_action = 'flag_suspicion' then
    -- Décision humaine : conserve les photos 60 jours de plus pour la procédure
    update attempts set suspicion_at = now(), suspicion_note = left(p_arg->>'note', 500) where id = a.id;
    perform _log(a.id, 'staff_suspicion', 'warning', jsonb_build_object('by', p_actor, 'note', left(p_arg->>'note', 500)), null);
  elsif p_action = 'clear_suspicion' then
    update attempts set suspicion_at = null, suspicion_note = null where id = a.id;
    perform _log(a.id, 'staff_suspicion_cleared', 'info', jsonb_build_object('by', p_actor), null);
  elsif p_action = 'set_verdict' then
    -- Décision forcée : seulement sur une copie rendue, toujours avec un motif.
    if a.status in ('pending', 'in_progress') then raise exception 'attempt_not_finished' using errcode = 'P0001'; end if;
    if p_arg->>'verdict' is null then
      update attempts set verdict_override = null, verdict_reason = null, verdict_by = p_actor, verdict_at = now() where id = a.id;
    else
      if p_arg->>'verdict' not in ('pass', 'review', 'fail') then raise exception 'bad_verdict' using errcode = 'P0001'; end if;
      if length(trim(coalesce(p_arg->>'reason', ''))) < 3 then raise exception 'reason_required' using errcode = 'P0001'; end if;
      update attempts set verdict_override = p_arg->>'verdict', verdict_reason = left(trim(p_arg->>'reason'), 1000),
                          verdict_by = p_actor, verdict_at = now() where id = a.id;
    end if;
    perform _log(a.id, 'staff_verdict', 'info', jsonb_build_object('by', p_actor, 'verdict', p_arg->>'verdict',
                 'reason', left(p_arg->>'reason', 1000)), null);
    perform _enqueue_webhook('attempt.verdict', jsonb_build_object(
      'attempt_id', a.id, 'test_id', a.test_id, 'candidate_id', a.candidate_id,
      'candidate_email', (select email from profiles where id = a.candidate_id),
      'admission', _attempt_report(a.id),
      'external_ref', (select i.external_ref from invites i join profiles pr on pr.email = i.email
                       where i.test_id = a.test_id and pr.id = a.candidate_id)));
  elsif p_action = 'reset_attempt' then
    if not _is_admin_user(p_actor) then raise exception 'forbidden' using errcode = '42501'; end if;
    delete from attempts where id = a.id;
    return jsonb_build_object('ok', true, 'deleted', true);
  else
    raise exception 'unknown_action' using errcode = 'P0001';
  end if;
  return jsonb_build_object('ok', true);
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

------------------------------------------------------------
-- Tableau de bord candidat (lecture seule, sans scores)
------------------------------------------------------------
create or replace function public.my_dashboard()
returns table(test_id uuid, title text, description text, duration_minutes int,
              opens_at timestamptz, closes_at timestamptz, status attempt_status)
language sql stable security definer set search_path = public as $$
  select t.id, t.title, t.description, t.duration_minutes, t.opens_at, t.closes_at, a.status
  from tests t
  left join attempts a on a.test_id = t.id and a.candidate_id = auth.uid()
  where t.is_published
    and (not t.invite_only or exists(
      select 1 from invites i where i.test_id = t.id
        and i.email = (select lower(email) from profiles where id = auth.uid())))
  order by t.created_at desc;
$$;

------------------------------------------------------------
-- RGPD : médias à purger après la durée de conservation
------------------------------------------------------------
create or replace function public.media_to_purge()
returns table(attempt_id uuid, snapshot_paths text[], identity_paths jsonb)
language sql stable security definer set search_path = public as $$
  select a.id,
         array(select e.detail->>'path' from proctor_events e
               where e.attempt_id = a.id and e.kind = 'snapshot' and e.detail ? 'path'),
         a.identity_paths
  from attempts a join tests t on t.id = a.test_id
  where a.status in ('submitted', 'terminated', 'expired')
    and a.media_purged_at is null
    and a.submitted_at < now() - make_interval(days => t.retention_days)
    and (a.suspicion_at is null or a.suspicion_at < now() - interval '60 days');
$$;

create or replace function public.mark_media_purged(p_attempt uuid)
returns void language sql security definer set search_path = public as $$
  update attempts set media_purged_at = now(), identity_paths = null where id = p_attempt;
  select _log(p_attempt, 'media_purged', 'info', null, null);
$$;

------------------------------------------------------------
-- API : quota par clé (fenêtre fixe d'une minute)
------------------------------------------------------------
create or replace function public.api_rate_hit(p_key uuid, p_limit int)
returns boolean language plpgsql security definer set search_path = public as $$
declare v_hits int;
begin
  insert into api_rate(key_id, window_start, hits) values (p_key, date_trunc('minute', now()), 1)
  on conflict (key_id, window_start) do update set hits = api_rate.hits + 1
  returning hits into v_hits;
  delete from api_rate where window_start < now() - interval '1 hour';
  update api_keys set last_used_at = now() where id = p_key;
  return v_hits <= p_limit;
end; $$;

------------------------------------------------------------
-- Admission : score par domaine, planchers, accusé de réception,
-- statistiques par question, suivi en direct
------------------------------------------------------------

-- Score par domaine et décision indicative (seuil global + planchers).
create or replace function public._verdict_label(p text)
returns text language sql immutable as $$
  select case p when 'pass' then 'Test réussi' when 'review' then 'À statuer' when 'fail' then 'Test échoué' end;
$$;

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

-- Accusé de réception affiché au candidat quand il rend sa copie.
create or replace function public._receipt(p_attempt uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'reference', upper(substr(encode(sha256(convert_to(a.id::text || coalesce(a.submitted_at::text, '') || coalesce(a.last_event_hash, ''), 'UTF8')), 'hex'), 1, 12)),
    'submitted_at', a.submitted_at,
    'answered', (select count(*) from answers an where an.attempt_id = a.id and an.response is not null and an.response <> '{}'::jsonb),
    'questions', coalesce(array_length(a.question_order, 1), 0))
  from attempts a where a.id = p_attempt;
$$;

-- Rapport d'une tentative (fiche jury). Personnel seulement.
create or replace function public.attempt_report(p_attempt uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return _attempt_report(p_attempt) || jsonb_build_object('receipt', _receipt(p_attempt));
end; $$;

-- Résultats d'une épreuve (note sur 20, résultat, décision forcée), pour la liste
-- des tentatives et les exports. Réservé à l'équipe.
create or replace function public.test_results(p_test uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_object_agg(a.id, _attempt_report(a.id)) from attempts a where a.test_id = p_test), '{}'::jsonb);
end; $$;

-- Statistiques par question sur les copies terminées :
--   reussite      = score moyen obtenu (0 à 1)
--   discrimination = réussite du quart supérieur moins celle du quart inférieur
-- Une question que tout le monde réussit, que personne ne réussit, ou qui ne
-- sépare pas les bons des moins bons candidats est signalée.
create or replace function public.item_stats(p_test uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  with fin as (
    select a.id, a.question_order, case when a.max_score > 0 then a.score / a.max_score else 0 end as total,
           ntile(4) over (order by case when a.max_score > 0 then a.score / a.max_score else 0 end) as quart
    from attempts a where a.test_id = p_test and a.status in ('submitted', 'expired', 'terminated')
      and not _preview_attempt(a.test_id, a.candidate_id)
  ), it as (
    select q.id, q.position, q.domain, q.variant_group, q.type, left(q.prompt, 160) as prompt, q.points, f.quart,
           case when q.points > 0 then coalesce(an.score, 0) / q.points else 0 end as r,
           an.response is not null as answered
    from fin f
    join questions q on q.id = any(f.question_order)
    left join answers an on an.attempt_id = f.id and an.question_id = q.id
    where q.type <> 'long_text' or an.score is not null
  ), agg as (
    select id, position, domain, variant_group, type, prompt, count(*) as n,
           round(avg(r), 3) as reussite,
           round(count(*) filter (where not answered)::numeric / count(*), 3) as sans_reponse,
           round(coalesce(avg(r) filter (where quart = 4), 0) - coalesce(avg(r) filter (where quart = 1), 0), 3) as discrimination
    from it group by id, position, domain, variant_group, type, prompt
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', id, 'position', position, 'domain', domain, 'variant_group', variant_group, 'type', type,
      'prompt', prompt, 'n', n, 'reussite', reussite, 'sans_reponse', sans_reponse, 'discrimination', discrimination,
      'alerte', case when n < 10 then null
                     when reussite >= 0.9 then 'trop facile'
                     when reussite <= 0.15 then 'trop difficile'
                     when discrimination < 0.15 then 'ne départage pas'
                     else null end)
    order by position, variant_group nulls first, id), '[]'::jsonb)
  into v from agg;
  return jsonb_build_object('copies', (select count(*) from attempts where test_id = p_test and status in ('submitted', 'expired', 'terminated')
                                         and not _preview_attempt(test_id, candidate_id)), 'questions', v);
end; $$;

-- Vue en direct pour le surveillant : épreuves en cours et dernières alertes.
create or replace function public.staff_live(p_test uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  select coalesce(jsonb_agg(row_to_json(x)::jsonb order by x.alertes_recentes desc, x.nom), '[]'::jsonb) into v from (
    select a.id, coalesce(p.full_name, p.email) as nom, a.status, a.violation_count as infractions,
           a.current_index + 1 as question, coalesce(array_length(a.question_order, 1), 0) as total,
           greatest(0, extract(epoch from a.deadline_at - now()))::int as secondes_restantes,
           extract(epoch from now() - a.last_seen_at)::int as silence,
           a.extra_minutes as tiers_temps,
           (select count(*) from proctor_events e where e.attempt_id = a.id and e.severity in ('warning', 'violation', 'critical')
              and e.created_at > now() - interval '2 minutes') as alertes_recentes,
           (select coalesce(jsonb_agg(jsonb_build_object('kind', e.kind, 'severity', e.severity, 'at', e.created_at) order by e.seq desc), '[]'::jsonb)
              from (select * from proctor_events e2 where e2.attempt_id = a.id and e2.severity in ('warning', 'violation', 'critical')
                    order by e2.seq desc limit 4) e) as alertes,
           exists (select 1 from proctor_events e where e.attempt_id = a.id and e.kind in ('camera_refused', 'camera_off')) as camera_absente
    from attempts a join profiles p on p.id = a.candidate_id
    where a.test_id = p_test and (a.status = 'in_progress' or (a.status <> 'pending' and a.submitted_at > now() - interval '15 minutes'))
  ) x;
  return jsonb_build_object('now', now(), 'attempts', v,
    'en_attente', (select count(*) from attempts where test_id = p_test and status = 'pending'),
    'rendus', (select count(*) from attempts where test_id = p_test and status in ('submitted', 'expired', 'terminated')));
end; $$;

------------------------------------------------------------
-- Accès des candidats par code (sans inscription) et premier admin
------------------------------------------------------------
create table if not exists access_failures (
  id bigserial primary key,
  ip text,
  at timestamptz not null default now()
);
create index if not exists access_failures_at on access_failures(at);
alter table access_failures enable row level security;
revoke all on access_failures from anon, authenticated;

-- Code de convocation -> candidat et épreuve. Réservé au serveur (service_role).
-- Limites : 10 échecs par IP et 300 échecs au total sur 10 minutes.
create or replace function public.access_by_code(p_code text, p_ip text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  inv invites;
  t tests;
begin
  delete from access_failures where at < now() - interval '1 day';
  if p_ip is not null and (select count(*) from access_failures where ip = p_ip and at > now() - interval '10 minutes') >= 10 then
    raise exception 'too_many_attempts' using errcode = 'P0001';
  end if;
  if (select count(*) from access_failures where at > now() - interval '10 minutes') >= 300 then
    raise exception 'too_many_attempts' using errcode = 'P0001';
  end if;
  if length(v_code) between 8 and 32 then
    select * into inv from invites where upper(replace(code, '-', '')) = v_code;
  end if;
  if inv.id is not null then select * into t from tests where id = inv.test_id and (is_published or inv.preview); end if;
  if inv.id is null or t.id is null then
    insert into access_failures(ip) values (p_ip);
    return jsonb_build_object('ok', false);
  end if;
  return jsonb_build_object('ok', true, 'email', inv.email, 'full_name', inv.full_name,
                            'test_id', inv.test_id, 'code', inv.code);
end; $$;

-- Premier administrateur : seulement tant qu'aucun admin n'existe.
create or replace function public.staff_bootstrap(p_user uuid)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from profiles where role = 'admin') then return false; end if;
  update profiles set role = 'admin' where id = p_user;
  return found;
end; $$;

revoke execute on function public.access_by_code(text, text), public.staff_bootstrap(uuid) from public, anon, authenticated;
grant execute on function public.access_by_code(text, text), public.staff_bootstrap(uuid) to service_role;

------------------------------------------------------------
-- Note calculée par le serveur (types sql, password, blocks)
------------------------------------------------------------
-- Appelée par le serveur juste après exam_save_answer, avec la note qu'il a calculée
-- à partir de la réponse enregistrée. Ignorée si la réponse a changé entre-temps.
create or replace function public.exam_set_auto_score(p_attempt uuid, p_question uuid, p_response jsonb, p_score numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_points numeric; v_n int;
begin
  select q.points into v_points from questions q join attempts a on a.id = p_attempt
    where q.id = p_question and q.type in ('sql', 'password', 'blocks', 'subnet', 'netpuzzle', 'sokoban', 'robot', 'adsim', 'tickets', 'feed', 'evtx', 'bash', 'sim') and a.status = 'in_progress';
  if v_points is null then return jsonb_build_object('ok', false); end if;
  update answers set auto_score = least(v_points, greatest(0, coalesce(p_score, 0)))
    where attempt_id = p_attempt and question_id = p_question and response = p_response;
  get diagnostics v_n = row_count;
  return jsonb_build_object('ok', v_n = 1);
end; $$;

------------------------------------------------------------
-- Pause et scan à 360° de la pièce (filmé au téléphone)
------------------------------------------------------------
-- Reprise : le temps de pause est rendu au candidat (chrono global, question en cours, outils).
create or replace function public._resume_attempt(p_attempt uuid, p_kind text, p_detail jsonb)
returns attempts language plpgsql security definer set search_path = public as $$
declare a attempts; v_gap interval;
begin
  select * into a from attempts where id = p_attempt for update;
  if a.paused_at is null or a.status <> 'in_progress' then return a; end if;
  v_gap := now() - a.paused_at;
  update attempts set deadline_at = deadline_at + v_gap,
    q_deadline_at = case when q_deadline_at is null then null else q_deadline_at + v_gap end,
    paused_at = null, pause_reason = null, scan_token_hash = null, scan_token_at = null
    where id = a.id returning * into a;
  update external_sessions set deadline_at = deadline_at + v_gap where attempt_id = a.id and not final;
  perform _log(a.id, p_kind, case when p_kind = 'room_scan_missing' then 'critical' else 'info' end,
    coalesce(p_detail, '{}'::jsonb) || jsonb_build_object('pause_s', round(extract(epoch from v_gap))), null);
  return a;
end; $$;

-- Le poste du candidat demande le lien du QR code : un nouveau jeton (haché ici) remplace l'ancien.
create or replace function public.exam_scan_link(p_user uuid, p_attempt uuid, p_token_hash text,
                                                 p_scan_hash text, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a attempts;
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  if a.paused_at is null then return jsonb_build_object('status', a.status, 'paused', false); end if;
  if p_scan_hash !~ '^[0-9a-f]{64}$' then raise exception 'bad_token' using errcode = 'P0001'; end if;
  update attempts set scan_token_hash = p_scan_hash, scan_token_at = now() where id = a.id;
  return jsonb_build_object('status', a.status, 'paused', true);
end; $$;

-- Le téléphone présente le jeton du QR code (valable 30 minutes).
create or replace function public.scan_lookup(p_scan_hash text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a attempts; t tests;
begin
  select * into a from attempts where scan_token_hash = p_scan_hash and p_scan_hash ~ '^[0-9a-f]{64}$'
    and status = 'in_progress' and paused_at is not null and scan_token_at > now() - interval '30 minutes';
  if a.id is null then raise exception 'scan_invalid' using errcode = 'P0001'; end if;
  select * into t from tests where id = a.test_id;
  return jsonb_build_object('attempt_id', a.id, 'title', t.title);
end; $$;

-- Vidéo reçue : journalisée pour le surveillant, puis l'épreuve reprend.
create or replace function public.scan_complete(p_scan_hash text, p_path text, p_seconds int, p_ip text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  v := scan_lookup(p_scan_hash);
  if p_path is null or p_path !~ ('^' || (v->>'attempt_id') || '/[0-9a-zA-Z._-]+$') then
    raise exception 'bad_path' using errcode = 'P0001';
  end if;
  perform _log((v->>'attempt_id')::uuid, 'room_scan', 'info',
    jsonb_build_object('path', p_path, 'seconds', p_seconds, 'ip', p_ip), p_ip);
  perform _resume_attempt((v->>'attempt_id')::uuid, 'exam_resumed', jsonb_build_object('by', 'room_scan'));
  return jsonb_build_object('ok', true);
end; $$;

-- Le surveillant reprend l'épreuve lui-même (pas de téléphone, vidéo inutilisable…).
create or replace function public.staff_resume(p_actor uuid, p_attempt uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a attempts;
begin
  if not _is_staff_user(p_actor) then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into a from attempts where id = p_attempt;
  if a.id is null then raise exception 'attempt_not_found' using errcode = 'P0002'; end if;
  if a.paused_at is null then return jsonb_build_object('resumed', false); end if;
  perform _resume_attempt(a.id, 'exam_resumed', jsonb_build_object('by', 'staff', 'actor', p_actor));
  return jsonb_build_object('resumed', true);
end; $$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('room-scans', 'room-scans', false, 41943040, array['video/webm', 'video/mp4', 'video/quicktime'])
  on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

------------------------------------------------------------
-- Messagerie candidat / surveillant pendant l'épreuve
------------------------------------------------------------
create table if not exists exam_messages (
  id bigserial primary key,
  attempt_id uuid not null references attempts(id) on delete cascade,
  sender text not null check (sender in ('candidate', 'staff')),
  author uuid references profiles(id) on delete set null,
  body text not null check (length(body) between 1 and 1000),
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index if not exists exam_messages_attempt on exam_messages (attempt_id, id);
alter table exam_messages enable row level security;
revoke all on exam_messages from anon, authenticated;
grant select on exam_messages to authenticated;
drop policy if exists "messages staff read" on exam_messages;
create policy "messages staff read" on exam_messages for select to authenticated using (is_staff());

-- Le candidat écrit au surveillant : session vérifiée, 3 messages par minute, 40 au total.
create or replace function public.exam_send_message(p_user uuid, p_attempt uuid, p_token_hash text,
                                                    p_body text, p_ip text, p_ua text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  a attempts;
  v_body text := btrim(coalesce(p_body, ''));
begin
  a := _load_session(p_user, p_attempt, p_token_hash, p_ip, p_ua);
  if a.status <> 'in_progress' then return jsonb_build_object('status', a.status); end if;
  if length(v_body) = 0 or length(v_body) > 1000 then raise exception 'message_invalid' using errcode = 'P0001'; end if;
  if (select count(*) from exam_messages where attempt_id = a.id and sender = 'candidate'
        and created_at > now() - interval '1 minute') >= 3
     or (select count(*) from exam_messages where attempt_id = a.id and sender = 'candidate') >= 40 then
    raise exception 'message_rate' using errcode = 'P0001';
  end if;
  insert into exam_messages (attempt_id, sender, author, body) values (a.id, 'candidate', p_user, v_body);
  return jsonb_build_object('status', a.status, 'sent', true);
end; $$;

-- Le surveillant répond (ou écrit le premier). Les messages du candidat passent en « lus ».
create or replace function public.staff_send_message(p_actor uuid, p_attempt uuid, p_body text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_body text := btrim(coalesce(p_body, ''));
  v_status attempt_status;
begin
  if not _is_staff_user(p_actor) then raise exception 'forbidden' using errcode = '42501'; end if;
  select status into v_status from attempts where id = p_attempt;
  if v_status is null then raise exception 'attempt_not_found' using errcode = 'P0002'; end if;
  if v_status <> 'in_progress' then raise exception 'attempt_not_running' using errcode = 'P0001'; end if;
  if length(v_body) = 0 or length(v_body) > 1000 then raise exception 'message_invalid' using errcode = 'P0001'; end if;
  update exam_messages set read_at = now() where attempt_id = p_attempt and sender = 'candidate' and read_at is null;
  insert into exam_messages (attempt_id, sender, author, body) values (p_attempt, 'staff', p_actor, v_body);
  return jsonb_build_object('sent', true);
end; $$;

create or replace function public.staff_read_messages(p_actor uuid, p_attempt uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _is_staff_user(p_actor) then raise exception 'forbidden' using errcode = '42501'; end if;
  update exam_messages set read_at = now() where attempt_id = p_attempt and sender = 'candidate' and read_at is null;
  return jsonb_build_object('ok', true);
end; $$;

revoke execute on function public.exam_send_message(uuid, uuid, text, text, text, text),
  public.staff_send_message(uuid, uuid, text), public.staff_read_messages(uuid, uuid) from public, anon, authenticated;
grant execute on function public.exam_send_message(uuid, uuid, text, text, text, text),
  public.staff_send_message(uuid, uuid, text), public.staff_read_messages(uuid, uuid) to service_role;
grant all on exam_messages to service_role;
grant usage on sequence exam_messages_id_seq to service_role;

------------------------------------------------------------
-- Droits d'exécution : tout est fermé, puis ouvert au strict nécessaire
------------------------------------------------------------
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.is_admin(), public.is_staff(), public.my_dashboard() to authenticated;
grant execute on function public.attempt_report(uuid), public.item_stats(uuid), public.staff_live(uuid), public.test_results(uuid) to authenticated;
grant execute on all functions in schema public to service_role;

------------------------------------------------------------
-- Stockage
------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('snapshots', 'snapshots', false, 307200, array['image/jpeg', 'image/webp'])
  on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('identity', 'identity', false, 3145728, array['image/jpeg', 'image/webp', 'image/png'])
  on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('question-images', 'question-images', true, 5242880,
          array['image/jpeg', 'image/png', 'image/webp', 'image/gif'])
  on conflict (id) do update set file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Captures et pièces d'identité : seul le staff lit ; l'écriture se fait
-- par le serveur (service_role), jamais par le navigateur du candidat.
create policy "proctor media staff read" on storage.objects for select to authenticated
  using (bucket_id in ('snapshots', 'identity', 'room-scans') and public.is_staff());

create policy "question-images admin write" on storage.objects for insert to authenticated
  with check (bucket_id = 'question-images' and public.is_admin());
create policy "question-images admin update" on storage.objects for update to authenticated
  using (bucket_id = 'question-images' and public.is_admin());
create policy "question-images admin delete" on storage.objects for delete to authenticated
  using (bucket_id = 'question-images' and public.is_admin());

------------------------------------------------------------
-- Ensuite :
--   1. Désactiver les inscriptions publiques (Authentication > Sign In / Providers >
--      Allow new users to sign up) : les candidats entrent avec leur code.
--   2. Créer le premier admin sur /equipe/creer avec STAFF_SETUP_TOKEN.
--   3. Planifier /api/cron/maintenance toutes les minutes (voir README).
------------------------------------------------------------

-- ===== Plateforme v2 (voir migrations/2026-11-23-plateforme-v2.sql) =====
-- Plateforme v2 : tirage par domaine, salles et campus, tiers-temps par étudiant,
-- difficulté et versions des questions, origine des copies de questions.

alter table tests add column if not exists draw_rules jsonb
  check (draw_rules is null or (jsonb_typeof(draw_rules) = 'object' and octet_length(draw_rules::text) <= 5000));
alter table tests add column if not exists room text check (room is null or length(room) <= 100);
alter table tests add column if not exists campus text check (campus is null or length(campus) <= 60);

alter table questions add column if not exists difficulty text check (difficulty is null or difficulty in ('facile', 'moyen', 'difficile'));
alter table questions add column if not exists origin_id uuid;
alter table question_bank add column if not exists difficulty text check (difficulty is null or difficulty in ('facile', 'moyen', 'difficile'));

-- Tiers-temps et aménagements, saisis une fois par étudiant et appliqués à toutes ses épreuves
create table if not exists student_accommodations (
  email text primary key check (email = lower(email) and length(email) <= 320),
  extra_minutes int not null default 0 check (extra_minutes between 0 and 600),
  note text check (note is null or length(note) <= 500),
  updated_by uuid references profiles(id) on delete set null,
  updated_at timestamptz not null default now()
);
alter table student_accommodations enable row level security;
drop policy if exists "accommodations admin all" on student_accommodations;
create policy "accommodations admin all" on student_accommodations for all to authenticated using (is_admin()) with check (is_admin());
drop policy if exists "accommodations staff read" on student_accommodations;
create policy "accommodations staff read" on student_accommodations for select to authenticated using (is_staff());
revoke all on student_accommodations from anon;

-- Historique des versions : chaque modification d'une question (examen ou banque) garde l'état précédent
create table if not exists question_versions (
  id bigint generated always as identity primary key,
  question_id uuid not null,
  source text not null check (source in ('exam', 'bank')),
  snapshot jsonb not null,
  changed_by uuid,
  changed_at timestamptz not null default now()
);
create index if not exists question_versions_q on question_versions (question_id, changed_at desc);
alter table question_versions enable row level security;
drop policy if exists "versions staff read" on question_versions;
create policy "versions staff read" on question_versions for select to authenticated using (is_staff());
revoke all on question_versions from anon;

create or replace function public._question_version() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_snap jsonb;
begin
  if tg_table_name = 'questions' then
    v_snap := to_jsonb(old) || jsonb_build_object('correct', (select correct from answer_keys where question_id = old.id));
    insert into question_versions(question_id, source, snapshot, changed_by) values (old.id, 'exam', v_snap, auth.uid());
  elsif tg_table_name = 'question_bank' then
    insert into question_versions(question_id, source, snapshot, changed_by) values (old.id, 'bank', to_jsonb(old), auth.uid());
  elsif tg_table_name = 'answer_keys' then
    insert into question_versions(question_id, source, snapshot, changed_by)
    select q.id, 'exam', to_jsonb(q) || jsonb_build_object('correct', old.correct), auth.uid() from questions q where q.id = old.question_id;
  end if;
  return new;
end; $$;
drop trigger if exists questions_version on questions;
create trigger questions_version after update on questions for each row
  when (old.prompt is distinct from new.prompt or old.options is distinct from new.options or old.points is distinct from new.points
        or old.explanation is distinct from new.explanation or old.domain is distinct from new.domain or old.difficulty is distinct from new.difficulty)
  execute function _question_version();
drop trigger if exists bank_version on question_bank;
create trigger bank_version after update on question_bank for each row
  when (old.prompt is distinct from new.prompt or old.options is distinct from new.options or old.correct is distinct from new.correct
        or old.points is distinct from new.points or old.explanation is distinct from new.explanation)
  execute function _question_version();
drop trigger if exists keys_version on answer_keys;
create trigger keys_version after update on answer_keys for each row
  when (old.correct is distinct from new.correct) execute function _question_version();

-- Statistiques par option de QCM : combien de copies ont choisi chaque réponse (distracteurs jamais choisis)
create or replace function public.option_stats(p_test uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((
    select jsonb_object_agg(question_id, counts) from (
      select an.question_id, jsonb_object_agg(opt, n) as counts from (
        select an.question_id, o.value as opt, count(*) as n
        from answers an
        join attempts a on a.id = an.attempt_id and a.test_id = p_test and a.status in ('submitted', 'expired', 'terminated')
          and not _preview_attempt(a.test_id, a.candidate_id)
        join questions q on q.id = an.question_id and q.type in ('mcq_single', 'mcq_multi')
        cross join lateral jsonb_array_elements_text(case when jsonb_typeof(an.response->'selected') = 'array' then an.response->'selected'
                                                          when jsonb_typeof(an.response) = 'array' then an.response else '[]'::jsonb end) o(value)
        group by an.question_id, o.value) an
      group by an.question_id) x), '{}'::jsonb);
end; $$;

-- Difficulté estimée d'après les copies : facile au-dessus de 75 % de réussite, difficile sous 40 %
create or replace function public.estimate_difficulty(p_test uuid)
returns int language plpgsql security definer set search_path = public as $$
declare v int := 0; r jsonb;
begin
  if not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  for r in select * from jsonb_array_elements(item_stats(p_test)->'questions') loop
    if (r->>'n')::int >= 5 and r->>'reussite' is not null then
      update questions set difficulty = case when (r->>'reussite')::numeric >= 0.75 then 'facile'
                                             when (r->>'reussite')::numeric < 0.40 then 'difficile' else 'moyen' end
      where id = (r->>'id')::uuid and difficulty is distinct from case when (r->>'reussite')::numeric >= 0.75 then 'facile'
                                             when (r->>'reussite')::numeric < 0.40 then 'difficile' else 'moyen' end;
      if found then v := v + 1; end if;
    end if;
  end loop;
  return v;
end; $$;

-- Classes (promos) créées par l'équipe, en plus de celles déduites des épreuves
create table if not exists classes (
  name text primary key check (length(name) between 1 and 80),
  campus text check (campus is null or length(campus) <= 60),
  created_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
alter table classes enable row level security;
drop policy if exists "classes admin all" on classes;
create policy "classes admin all" on classes for all to authenticated using (is_admin()) with check (is_admin());
drop policy if exists "classes staff read" on classes;
create policy "classes staff read" on classes for select to authenticated using (is_staff());
revoke all on classes from anon;

-- Supprimer une épreuve ne fait plus perdre ses questions : elles sont versées
-- dans la banque avant la suppression (sans doublon d'énoncé pour un même type).
create or replace function public._archive_test_questions() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_f text := lower(coalesce(old.formation, ''));
  v_level text := case
    when v_f ~ '(bachelor|licence|^b)\s*[1-3]' then 'B' || substring(v_f from '(?:bachelor|licence|^b)\s*([1-3])')
    when v_f ~ '(mast[eè]re|master|msc|^m)\s*[12]' then 'M' || substring(v_f from '(?:mast[eè]re|master|msc|^m)\s*([12])')
    else 'Tous' end;
begin
  insert into question_bank(level, domain, type, prompt, options, correct, points, explanation, image_url, time_limit_s, terminal, external, source, difficulty)
  select v_level, q.domain, q.type, left(q.prompt, 20000), q.options, k.correct, least(q.points, 1000), q.explanation, q.image_url, q.time_limit_s,
         case when qt.question_id is not null then jsonb_build_object('scenario', qt.scenario, 'flag', qt.flag) end,
         case when qe.question_id is not null then jsonb_build_object('tool', qe.tool, 'label', qe.label, 'time_limit_s', qe.time_limit_s,
                                                                      'scenario', qe.scenario, 'answer_key', qe.answer_key) end,
         left('Épreuve supprimée : ' || old.title, 200), q.difficulty
  from questions q
  left join answer_keys k on k.question_id = q.id
  left join question_terminals qt on qt.question_id = q.id
  left join question_externals qe on qe.question_id = q.id
  where q.test_id = old.id and length(q.prompt) >= 1
    and not exists (select 1 from question_bank b where b.type = q.type and md5(b.prompt) = md5(q.prompt));
  return old;
end; $$;
drop trigger if exists tests_archive_questions on tests;
create trigger tests_archive_questions before delete on tests for each row execute function _archive_test_questions();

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


-- Correction d'erreur répercutée : recopie une question (d'une épreuve ou de la banque)
-- dans ses copies (questions.origin_id) des épreuves où personne n'a encore composé.
create or replace function public.propagate_question(p_id uuid, p_source text default 'exam')
returns int language plpgsql security definer set search_path = public as $$
declare v int := 0; s record; q record;
begin
  if not is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_source = 'bank' then
    select prompt, options, correct, points, explanation, domain, difficulty, image_url into s from question_bank where id = p_id;
  else
    select q0.prompt, q0.options, k.correct, q0.points, q0.explanation, q0.domain, q0.difficulty, q0.image_url into s
    from questions q0 left join answer_keys k on k.question_id = q0.id where q0.id = p_id;
  end if;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  for q in select c.id from questions c
           where c.origin_id = p_id and c.id <> p_id
             and not exists (select 1 from attempts a where a.test_id = c.test_id and a.status <> 'pending'
                             and not _preview_attempt(a.test_id, a.candidate_id)) loop
    update questions set prompt = s.prompt, options = s.options, points = s.points, explanation = s.explanation,
                         domain = s.domain, difficulty = s.difficulty, image_url = s.image_url where id = q.id;
    insert into answer_keys(question_id, correct) values (q.id, s.correct)
      on conflict (question_id) do update set correct = excluded.correct;
    v := v + 1;
  end loop;
  return v;
end; $$;
revoke all on function public.propagate_question(uuid, text) from public, anon;
grant execute on function public.propagate_question(uuid, text) to authenticated;

-- Copies d'une question encore modifiables (pour annoncer la portée d'une correction)
create or replace function public.question_copies(p_id uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select case when not is_staff() then '[]'::jsonb else coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'test_id', c.test_id, 'title', t.title,
    'started', exists (select 1 from attempts a where a.test_id = c.test_id and a.status <> 'pending' and not _preview_attempt(a.test_id, a.candidate_id)))), '[]'::jsonb) end
  from questions c join tests t on t.id = c.test_id where c.origin_id = p_id and c.id <> p_id;
$$;
revoke all on function public.question_copies(uuid) from public, anon;
grant execute on function public.question_copies(uuid) to authenticated;
-- Mails automatiques et agenda : un compte Google de l'école, connecté par un administrateur,
-- envoie les convocations et une relance unique, et porte les examens dans son agenda.

-- Compte connecté (une seule ligne). Le jeton est chiffré (API_SECRETS_KEY) et n'est lu que par le serveur.
create table if not exists mail_account (
  id boolean primary key default true check (id),
  email text not null check (length(email) <= 320),
  token_sealed text not null,
  calendar_id text not null default 'primary',
  connected_by uuid references profiles(id) on delete set null,
  connected_at timestamptz not null default now(),
  last_error text,
  last_error_at timestamptz
);
alter table mail_account enable row level security;
revoke all on mail_account from anon, authenticated;

-- Journal des mails : une ligne par étudiant, épreuve et type, ce qui garantit un seul envoi de chaque
create table if not exists mail_log (
  id bigint generated always as identity primary key,
  test_id uuid not null references tests(id) on delete cascade,
  email text not null check (email = lower(email)),
  kind text not null check (kind in ('convocation', 'relance')),
  status text not null check (status in ('sent', 'failed')),
  error text check (error is null or length(error) <= 500),
  tries int not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (test_id, email, kind)
);
create index if not exists mail_log_recent on mail_log (updated_at desc);
alter table mail_log enable row level security;
drop policy if exists "mail_log staff read" on mail_log;
create policy "mail_log staff read" on mail_log for select to authenticated using (is_staff());
revoke all on mail_log from anon;
revoke insert, update, delete on mail_log from authenticated;

alter table tests add column if not exists mail_convocation boolean not null default true;
alter table tests add column if not exists mail_relance boolean not null default true;
alter table tests add column if not exists calendar_event_id text;
alter table tests add column if not exists calendar_hash text;

-- Créneaux individuels (tests d'admission) : date par inscription, événement d'agenda par candidat, rappels
alter table invites add column if not exists slot_at timestamptz;
alter table invites add column if not exists calendar_event_id text;
alter table invites add column if not exists calendar_hash text;
alter table mail_account add column if not exists calendar_synced_at timestamptz;
alter table mail_log drop constraint if exists mail_log_kind_check;
alter table mail_log add constraint mail_log_kind_check check (kind in ('convocation', 'relance', 'rappel_veille', 'rappel_10min'));
alter table tests add column if not exists slots boolean not null default false;
-- Inscription automatique depuis l'agenda du compte relié : les rendez-vous « Test technique <classe> - <prénom> »
-- (créés par HubSpot) inscrivent le candidat à l'épreuve dont le mot-clé d'agenda figure dans le titre.
alter table tests add column if not exists agenda_keyword text check (agenda_keyword is null or length(agenda_keyword) <= 60);

-- Rendez-vous « Test technique » vus dans l'agenda mais non rattachés à une épreuve (classe absente, invité manquant…)
create table if not exists agenda_inbox (
  event_id text primary key,
  title text,
  start_at timestamptz,
  email text,
  reason text not null,
  seen_at timestamptz not null default now()
);
alter table agenda_inbox enable row level security;
drop policy if exists "agenda_inbox staff read" on agenda_inbox;
create policy "agenda_inbox staff read" on agenda_inbox for select to authenticated using (is_staff());
revoke all on agenda_inbox from anon;
revoke insert, update, delete on agenda_inbox from authenticated;

-- Suivi : migrations appliquées, santé de la tâche planifiée, accès fermé sans créneau, avis de report.

-- Migrations appliquées (remplie par scripts/migrer.sh ; lue par la page « Mails et agenda »)
create table if not exists schema_migrations (
  name text primary key,
  applied_at timestamptz not null default now()
);
alter table schema_migrations enable row level security;
drop policy if exists "schema_migrations staff read" on schema_migrations;
create policy "schema_migrations staff read" on schema_migrations for select to authenticated using (is_staff());
revoke all on schema_migrations from anon;
revoke insert, update, delete on schema_migrations from authenticated;
-- Déjà en place avant ce suivi
insert into schema_migrations(name) values
  ('2026-11-17-sans-scan-piece.sql'), ('2026-11-17-banque-questions.sql'), ('2026-11-23-plateforme-v2.sql'),
  ('2026-11-23-mails-agenda.sql'), ('2026-11-23-creneaux.sql'), ('2026-11-23-agenda-hubspot.sql')
on conflict do nothing;

-- Santé des tâches planifiées : dernier passage, dernier passage réussi, dernière erreur
create table if not exists job_health (
  job text primary key,
  last_run_at timestamptz,
  last_ok_at timestamptz,
  last_error text,
  last_error_at timestamptz,
  detail jsonb
);
alter table job_health enable row level security;
drop policy if exists "job_health staff read" on job_health;
create policy "job_health staff read" on job_health for select to authenticated using (is_staff());
revoke all on job_health from anon;
revoke insert, update, delete on job_health from authenticated;

-- Créneau dont le candidat a été informé (convocation ou avis de report) : s'il diffère du créneau, un avis part
alter table invites add column if not exists slot_notified timestamptz;
alter table mail_log drop constraint if exists mail_log_kind_check;
alter table mail_log add constraint mail_log_kind_check check (kind in ('convocation', 'relance', 'rappel_veille', 'rappel_10min', 'report'));

-- Épreuve à créneaux individuels (case cochée ou mot-clé d'agenda) : sans créneau, pas d'accès.
-- L'ouverture est repoussée à l'infini ; une épreuve déjà commencée n'est pas touchée (seule la fermeture compte alors).
create or replace function public._slot_window(t tests, p_user uuid) returns tests
language plpgsql stable security definer set search_path = public as $$
declare v_slot timestamptz; v_extra int; v_email text; v_found boolean := false;
begin
  select lower(email) into v_email from profiles where id = p_user;
  select i.slot_at, i.extra_minutes, true into v_slot, v_extra, v_found from invites i where i.test_id = t.id and i.email = v_email and not i.preview;
  if v_slot is not null then
    v_extra := greatest(coalesce(v_extra, 0), coalesce((select extra_minutes from student_accommodations where email = v_email), 0));
    t.opens_at := v_slot - interval '10 minutes';
    t.closes_at := v_slot + make_interval(mins => t.duration_minutes + v_extra + 15);
  elsif coalesce(v_found, false) and (t.slots or coalesce(trim(t.agenda_keyword), '') <> '') then
    t.opens_at := 'infinity';
  end if;
  return t;
end; $$;
