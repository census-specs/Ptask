-- =====================================================================
--  PTASK v1.5 — OBJECTIFS PARTAGÉS  (à lancer APRÈS ptask-supabase.sql et ptask-supabase-v2.sql)
--  Supabase → SQL Editor → New query → Run.  Rejouable sans risque.
--
--  Sécurité : les tables ne sont lisibles/modifiables par PERSONNE directement.
--  Tout passe par des fonctions (sg_…) qui vérifient qui est qui :
--    • admin  = créateur de l'objectif : attribue, valide, modifie, supprime
--    • membre = a rejoint avec un compte Ptask : prend / rend / marque « fait » ses tâches
--    • public (sans compte) = ne peut que LIRE la page publique via sg_public(slug)
--                             (prénoms + tâches + avancement ; jamais d'e-mail ni d'identifiant)
-- =====================================================================

do $$
begin
  if to_regclass('ptask.push_queue') is null then
    raise exception 'Lance d''abord ptask-supabase.sql puis ptask-supabase-v2.sql, puis ce script.';
  end if;
end $$;

-- ---------------------------------------------------------------------
--  Tables
-- ---------------------------------------------------------------------
create table if not exists ptask.shared_goals (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique check (slug ~ '^[a-z0-9-]{3,60}$'),
  owner_id    uuid not null references auth.users(id) on delete cascade,
  name        text not null check (char_length(name) between 1 and 80),
  description text not null default '' check (char_length(description) <= 600),
  color       text not null default '#65558F' check (color ~ '^#[0-9A-Fa-f]{6}$'),
  due         date,
  capacity    int  not null default 2 check (capacity between 1 and 100),
  status      text not null default 'open' check (status in ('open','done')),
  done_at     timestamptz,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists ptask.shared_members (
  goal_id      uuid not null references ptask.shared_goals(id) on delete cascade,
  user_id      uuid not null references auth.users(id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  role         text not null default 'member' check (role in ('admin','member')),
  joined_at    timestamptz not null default now(),
  primary key (goal_id, user_id)
);

create table if not exists ptask.shared_tasks (
  id            uuid primary key default gen_random_uuid(),
  goal_id       uuid not null references ptask.shared_goals(id) on delete cascade,
  title         text not null check (char_length(title) between 1 and 200),
  notes         text not null default '' check (char_length(notes) <= 500),
  dur           int check (dur between 1 and 1440),
  assignee_id   uuid references auth.users(id) on delete set null,
  assignee_name text check (char_length(assignee_name) <= 40),
  status        text not null default 'todo' check (status in ('todo','submitted','validated')),
  note          text not null default '' check (char_length(note) <= 300),
  position      int  not null default 0,
  submitted_at  timestamptz,
  validated_at  timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create index if not exists shared_members_user_idx on ptask.shared_members (user_id);
create index if not exists shared_tasks_goal_idx   on ptask.shared_tasks (goal_id);
create index if not exists shared_goals_owner_idx  on ptask.shared_goals (owner_id);

-- RLS activée SANS aucune règle = personne n'accède aux tables en direct
alter table ptask.shared_goals   enable row level security;
alter table ptask.shared_members enable row level security;
alter table ptask.shared_tasks   enable row level security;
revoke all on ptask.shared_goals, ptask.shared_members, ptask.shared_tasks from public, anon, authenticated;
grant select, insert, update, delete on ptask.shared_goals, ptask.shared_members, ptask.shared_tasks to service_role;

-- ---------------------------------------------------------------------
--  Fonctions internes (non appelables depuis l'extérieur)
-- ---------------------------------------------------------------------
create or replace function ptask._sg_uid() returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare u uuid := auth.uid();
begin
  if u is null then raise exception 'Connecte-toi à ton compte Ptask'; end if;
  return u;
end $$;

create or replace function ptask._sg_role(p_goal uuid, p_user uuid) returns text
language sql stable security definer set search_path = '' as $$
  select role from ptask.shared_members where goal_id = p_goal and user_id = p_user
$$;

create or replace function ptask._sg_admin(p_goal uuid) returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid();
begin
  if ptask._sg_role(p_goal, u) is distinct from 'admin' then raise exception 'Réservé à l''administrateur de l''objectif'; end if;
  return u;
end $$;

create or replace function ptask._sg_json(p_goal uuid, p_viewer uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', g.id, 'slug', g.slug, 'name', g.name, 'description', g.description, 'color', g.color,
    'due', g.due, 'capacity', g.capacity, 'status', g.status, 'done_at', g.done_at, 'created_at', g.created_at,
    'role', (select m.role from ptask.shared_members m where m.goal_id = g.id and m.user_id = p_viewer),
    'members', (select coalesce(jsonb_agg(jsonb_build_object('user_id', m.user_id, 'name', m.display_name, 'role', m.role) order by m.joined_at), '[]'::jsonb)
                from ptask.shared_members m where m.goal_id = g.id),
    'tasks', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'notes', t.notes, 'dur', t.dur,
                'assignee_id', t.assignee_id, 'assignee_name', t.assignee_name, 'status', t.status, 'note', t.note) order by t.position, t.created_at), '[]'::jsonb)
              from ptask.shared_tasks t where t.goal_id = g.id))
  from ptask.shared_goals g where g.id = p_goal
$$;

-- objectif terminé = au moins une tâche et toutes validées (se rouvre si on ajoute une tâche)
create or replace function ptask._sg_check_done(p_goal uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare n int; v int;
begin
  select count(*), count(*) filter (where status = 'validated') into n, v from ptask.shared_tasks where goal_id = p_goal;
  if n > 0 and n = v then
    update ptask.shared_goals set status = 'done', done_at = coalesce(done_at, now()), updated_at = now() where id = p_goal and status <> 'done';
  else
    update ptask.shared_goals set status = 'open', done_at = null, updated_at = now() where id = p_goal and status <> 'open';
  end if;
end $$;

create or replace function ptask._sg_clean(p text, p_max int) returns text
language sql immutable set search_path = '' as $$
  select left(btrim(regexp_replace(coalesce(p, ''), '[\r\n\t]+', ' ', 'g')), p_max)
$$;

-- ---------------------------------------------------------------------
--  Fonctions publiques (appelées par l'app et la page publique)
-- ---------------------------------------------------------------------

-- Créer un objectif partagé (le créateur devient administrateur). p_tasks = [{"title":"…","dur":30}, …]
create or replace function ptask.sg_create(p_name text, p_description text, p_color text, p_due date, p_capacity int, p_tasks jsonb, p_display_name text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid(); gid uuid; base text; s text; i int := 0; t jsonb; k int := 0; nm text := ptask._sg_clean(p_name, 80); dn text := ptask._sg_clean(p_display_name, 40);
begin
  if nm = '' then raise exception 'Donne un nom à l''objectif'; end if;
  if dn = '' then dn := 'Admin'; end if;
  if p_capacity is null or p_capacity < 1 or p_capacity > 100 then raise exception 'Nombre de personnes : entre 1 et 100'; end if;
  if (select count(*) from ptask.shared_goals where owner_id = u and status = 'open') >= 20 then raise exception 'Maximum 20 objectifs partagés en cours'; end if;
  if jsonb_typeof(coalesce(p_tasks, '[]'::jsonb)) <> 'array' or jsonb_array_length(coalesce(p_tasks, '[]'::jsonb)) > 60 then raise exception 'Maximum 60 tâches'; end if;

  base := regexp_replace(translate(lower(nm), 'àâäáãåéèêëíìîïóòôöõúùûüýÿçñœæ', 'aaaaaaeeeeiiiiooooouuuuyycnoa'), '[^a-z0-9]+', '-', 'g');
  base := btrim(left(base, 40), '-');
  if char_length(base) < 2 then base := 'objectif'; end if;
  loop
    s := base || '-' || substr(md5(random()::text || clock_timestamp()::text || i::text), 1, 5);
    exit when not exists (select 1 from ptask.shared_goals where slug = s);
    i := i + 1; if i > 20 then raise exception 'Impossible de créer le lien, réessaie'; end if;
  end loop;

  insert into ptask.shared_goals (slug, owner_id, name, description, color, due, capacity)
  values (s, u, nm, ptask._sg_clean(p_description, 600), coalesce(nullif(p_color, ''), '#65558F'), p_due, p_capacity) returning id into gid;
  insert into ptask.shared_members (goal_id, user_id, display_name, role) values (gid, u, dn, 'admin');
  for t in select * from jsonb_array_elements(coalesce(p_tasks, '[]'::jsonb)) loop
    if ptask._sg_clean(t->>'title', 200) <> '' then
      k := k + 1;
      insert into ptask.shared_tasks (goal_id, title, dur, position)
      values (gid, ptask._sg_clean(t->>'title', 200), nullif((t->>'dur')::int, 0), k);
    end if;
  end loop;
  return ptask._sg_json(gid, u);
end $$;

-- Mes objectifs partagés (admin ou membre)
create or replace function ptask.sg_mine() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid();
begin
  return coalesce((select jsonb_agg(ptask._sg_json(g.id, u) order by g.status, g.created_at desc)
                   from ptask.shared_goals g join ptask.shared_members m on m.goal_id = g.id and m.user_id = u), '[]'::jsonb);
end $$;

-- Page publique : lisible sans compte. Prénoms seulement, jamais d'identifiant ni d'e-mail.
create or replace function ptask.sg_public(p_slug text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'slug', g.slug, 'name', g.name, 'description', g.description, 'color', g.color, 'due', g.due,
    'capacity', g.capacity, 'status', g.status, 'done_at', g.done_at,
    'members', (select coalesce(jsonb_agg(jsonb_build_object('name', m.display_name, 'role', m.role,
                  'validated', (select count(*) from ptask.shared_tasks t where t.goal_id = g.id and t.assignee_id = m.user_id and t.status = 'validated')) order by m.joined_at), '[]'::jsonb)
                from ptask.shared_members m where m.goal_id = g.id),
    'tasks', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'title', t.title, 'notes', t.notes, 'dur', t.dur,
                'status', t.status, 'assignee_name', t.assignee_name) order by t.position, t.created_at), '[]'::jsonb)
              from ptask.shared_tasks t where t.goal_id = g.id))
  from ptask.shared_goals g where g.slug = lower(btrim(p_slug))
$$;

-- Rejoindre via le slug
create or replace function ptask.sg_join(p_slug text, p_display_name text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid(); g ptask.shared_goals; dn text := ptask._sg_clean(p_display_name, 40);
begin
  select * into g from ptask.shared_goals where slug = lower(btrim(p_slug)) for update;
  if not found then raise exception 'Objectif introuvable'; end if;
  if ptask._sg_role(g.id, u) is not null then return ptask._sg_json(g.id, u); end if;
  if g.status = 'done' then raise exception 'Cet objectif est déjà réalisé'; end if;
  if (select count(*) from ptask.shared_members where goal_id = g.id) >= g.capacity then raise exception 'Objectif complet : toutes les places sont prises'; end if;
  if dn = '' then dn := 'Membre'; end if;
  insert into ptask.shared_members (goal_id, user_id, display_name) values (g.id, u, dn);
  return ptask._sg_json(g.id, u);
end $$;

create or replace function ptask.sg_leave(p_goal uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid(); r text := ptask._sg_role(p_goal, u);
begin
  if r is null then raise exception 'Tu ne fais pas partie de cet objectif'; end if;
  if r = 'admin' then raise exception 'L''administrateur ne peut pas quitter : supprime l''objectif à la place'; end if;
  update ptask.shared_tasks set assignee_id = null, assignee_name = null, status = 'todo', submitted_at = null, updated_at = now()
   where goal_id = p_goal and assignee_id = u and status <> 'validated';
  delete from ptask.shared_members where goal_id = p_goal and user_id = u;
end $$;

create or replace function ptask.sg_remove_member(p_goal uuid, p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_admin(p_goal);
begin
  if p_user = u then raise exception 'Tu es l''administrateur'; end if;
  update ptask.shared_tasks set assignee_id = null, assignee_name = null, status = 'todo', submitted_at = null, updated_at = now()
   where goal_id = p_goal and assignee_id = p_user and status <> 'validated';
  delete from ptask.shared_members where goal_id = p_goal and user_id = p_user;
end $$;

-- Prendre une tâche libre
create or replace function ptask.sg_claim(p_task uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid(); t ptask.shared_tasks; nm text;
begin
  select * into t from ptask.shared_tasks where id = p_task for update;
  if not found then raise exception 'Tâche introuvable'; end if;
  select display_name into nm from ptask.shared_members where goal_id = t.goal_id and user_id = u;
  if nm is null then raise exception 'Rejoins d''abord l''objectif'; end if;
  if t.assignee_id is not null then raise exception 'Cette tâche est déjà prise'; end if;
  update ptask.shared_tasks set assignee_id = u, assignee_name = nm, status = 'todo', updated_at = now() where id = p_task;
  return ptask._sg_json(t.goal_id, u);
end $$;

-- Rendre une tâche (le titulaire, ou l'admin) — impossible une fois validée
create or replace function ptask.sg_release(p_task uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid(); t ptask.shared_tasks;
begin
  select * into t from ptask.shared_tasks where id = p_task for update;
  if not found then raise exception 'Tâche introuvable'; end if;
  if t.status = 'validated' then raise exception 'Tâche déjà validée'; end if;
  if t.assignee_id is distinct from u and ptask._sg_role(t.goal_id, u) is distinct from 'admin' then raise exception 'Ce n''est pas ta tâche'; end if;
  update ptask.shared_tasks set assignee_id = null, assignee_name = null, status = 'todo', submitted_at = null, updated_at = now() where id = p_task;
  return ptask._sg_json(t.goal_id, u);
end $$;

-- L'admin attribue (ou retire avec p_user = null)
create or replace function ptask.sg_assign(p_task uuid, p_user uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare t ptask.shared_tasks; u uuid; nm text;
begin
  select * into t from ptask.shared_tasks where id = p_task for update;
  if not found then raise exception 'Tâche introuvable'; end if;
  u := ptask._sg_admin(t.goal_id);
  if t.status = 'validated' then raise exception 'Tâche déjà validée'; end if;
  if p_user is null then
    update ptask.shared_tasks set assignee_id = null, assignee_name = null, status = 'todo', submitted_at = null, updated_at = now() where id = p_task;
  else
    select display_name into nm from ptask.shared_members where goal_id = t.goal_id and user_id = p_user;
    if nm is null then raise exception 'Cette personne n''a pas rejoint l''objectif'; end if;
    update ptask.shared_tasks set assignee_id = p_user, assignee_name = nm, status = 'todo', submitted_at = null, updated_at = now() where id = p_task;
  end if;
  return ptask._sg_json(t.goal_id, u);
end $$;

-- « J'ai fini » : en attente de validation (l'admin, lui, est validé directement)
create or replace function ptask.sg_submit(p_task uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid(); t ptask.shared_tasks; adm boolean;
begin
  select * into t from ptask.shared_tasks where id = p_task for update;
  if not found then raise exception 'Tâche introuvable'; end if;
  if t.assignee_id is distinct from u then raise exception 'Ce n''est pas ta tâche'; end if;
  if t.status <> 'todo' then raise exception 'Tâche déjà envoyée'; end if;
  adm := ptask._sg_role(t.goal_id, u) = 'admin';
  update ptask.shared_tasks set status = case when adm then 'validated' else 'submitted' end, note = '', submitted_at = now(),
         validated_at = case when adm then now() else null end, updated_at = now() where id = p_task;
  perform ptask._sg_check_done(t.goal_id);
  return ptask._sg_json(t.goal_id, u);
end $$;

create or replace function ptask.sg_unsubmit(p_task uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_uid(); t ptask.shared_tasks;
begin
  select * into t from ptask.shared_tasks where id = p_task for update;
  if not found then raise exception 'Tâche introuvable'; end if;
  if t.assignee_id is distinct from u then raise exception 'Ce n''est pas ta tâche'; end if;
  if t.status <> 'submitted' then raise exception 'Rien à annuler'; end if;
  update ptask.shared_tasks set status = 'todo', submitted_at = null, updated_at = now() where id = p_task;
  return ptask._sg_json(t.goal_id, u);
end $$;

-- L'admin valide (p_ok = true) ou renvoie avec un petit mot (p_ok = false)
create or replace function ptask.sg_validate(p_task uuid, p_ok boolean, p_note text default '') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare t ptask.shared_tasks; u uuid;
begin
  select * into t from ptask.shared_tasks where id = p_task for update;
  if not found then raise exception 'Tâche introuvable'; end if;
  u := ptask._sg_admin(t.goal_id);
  if t.status <> 'submitted' then raise exception 'Cette tâche n''attend pas de validation'; end if;
  if p_ok then
    update ptask.shared_tasks set status = 'validated', validated_at = now(), note = '', updated_at = now() where id = p_task;
  else
    update ptask.shared_tasks set status = 'todo', submitted_at = null, note = ptask._sg_clean(p_note, 300), updated_at = now() where id = p_task;
  end if;
  perform ptask._sg_check_done(t.goal_id);
  return ptask._sg_json(t.goal_id, u);
end $$;

-- Ajouter / modifier une tâche (admin) : p_task = null pour créer
create or replace function ptask.sg_task_save(p_goal uuid, p_task uuid, p_title text, p_dur int, p_notes text default '') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_admin(p_goal); ti text := ptask._sg_clean(p_title, 200);
begin
  if ti = '' then raise exception 'Donne un titre à la tâche'; end if;
  if p_task is null then
    if (select count(*) from ptask.shared_tasks where goal_id = p_goal) >= 60 then raise exception 'Maximum 60 tâches'; end if;
    insert into ptask.shared_tasks (goal_id, title, dur, notes, position)
    values (p_goal, ti, nullif(p_dur, 0), ptask._sg_clean(p_notes, 500), coalesce((select max(position) from ptask.shared_tasks where goal_id = p_goal), 0) + 1);
  else
    update ptask.shared_tasks set title = ti, dur = nullif(p_dur, 0), notes = ptask._sg_clean(p_notes, 500), updated_at = now() where id = p_task and goal_id = p_goal;
    if not found then raise exception 'Tâche introuvable'; end if;
  end if;
  perform ptask._sg_check_done(p_goal);
  return ptask._sg_json(p_goal, u);
end $$;

create or replace function ptask.sg_task_delete(p_task uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare t ptask.shared_tasks; u uuid;
begin
  select * into t from ptask.shared_tasks where id = p_task;
  if not found then raise exception 'Tâche introuvable'; end if;
  u := ptask._sg_admin(t.goal_id);
  delete from ptask.shared_tasks where id = p_task;
  perform ptask._sg_check_done(t.goal_id);
  return ptask._sg_json(t.goal_id, u);
end $$;

create or replace function ptask.sg_update(p_goal uuid, p_name text, p_description text, p_due date, p_capacity int, p_color text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_admin(p_goal); nm text := ptask._sg_clean(p_name, 80);
begin
  if nm = '' then raise exception 'Donne un nom à l''objectif'; end if;
  if p_capacity < (select count(*) from ptask.shared_members where goal_id = p_goal) then raise exception 'Il y a déjà plus de membres que ce nombre'; end if;
  update ptask.shared_goals set name = nm, description = ptask._sg_clean(p_description, 600), due = p_due, capacity = p_capacity,
         color = coalesce(nullif(p_color, ''), color), updated_at = now() where id = p_goal;
  return ptask._sg_json(p_goal, u);
end $$;

create or replace function ptask.sg_delete(p_goal uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := ptask._sg_admin(p_goal);
begin
  delete from ptask.shared_goals where id = p_goal;
end $$;

-- ---------------------------------------------------------------------
--  Droits d'exécution : jamais « public » par défaut
-- ---------------------------------------------------------------------
revoke all on function ptask._sg_uid(), ptask._sg_role(uuid, uuid), ptask._sg_admin(uuid), ptask._sg_json(uuid, uuid), ptask._sg_check_done(uuid), ptask._sg_clean(text, int) from public, anon, authenticated;

revoke all on function
  ptask.sg_create(text, text, text, date, int, jsonb, text), ptask.sg_mine(), ptask.sg_public(text), ptask.sg_join(text, text), ptask.sg_leave(uuid),
  ptask.sg_remove_member(uuid, uuid), ptask.sg_claim(uuid), ptask.sg_release(uuid), ptask.sg_assign(uuid, uuid), ptask.sg_submit(uuid), ptask.sg_unsubmit(uuid),
  ptask.sg_validate(uuid, boolean, text), ptask.sg_task_save(uuid, uuid, text, int, text), ptask.sg_task_delete(uuid), ptask.sg_update(uuid, text, text, date, int, text), ptask.sg_delete(uuid)
  from public, anon, authenticated;

grant execute on function
  ptask.sg_create(text, text, text, date, int, jsonb, text), ptask.sg_mine(), ptask.sg_join(text, text), ptask.sg_leave(uuid),
  ptask.sg_remove_member(uuid, uuid), ptask.sg_claim(uuid), ptask.sg_release(uuid), ptask.sg_assign(uuid, uuid), ptask.sg_submit(uuid), ptask.sg_unsubmit(uuid),
  ptask.sg_validate(uuid, boolean, text), ptask.sg_task_save(uuid, uuid, text, int, text), ptask.sg_task_delete(uuid), ptask.sg_update(uuid, text, text, date, int, text), ptask.sg_delete(uuid)
  to authenticated;

-- La page publique (sans compte) ne peut appeler QUE sg_public
grant usage on schema ptask to anon;
grant execute on function ptask.sg_public(text) to anon, authenticated;

notify pgrst, 'reload schema';
