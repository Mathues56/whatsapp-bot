-- Agent memory/session hardening.
-- Review before applying in production. Backend service_role keeps working, but
-- enabling RLS without compatible frontend policies can block panel reads.

create table if not exists public.conversation_session_state (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  cliente_id text not null,
  session_id text not null,
  telefone text,
  state_type text not null,
  state jsonb not null default '{}'::jsonb,
  expires_at timestamptz not null default (now() + interval '2 hours'),
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique (workspace_id, session_id, state_type)
);

alter table public.conversas_memoria
  add column if not exists workspace_id uuid references public.workspaces(id) on delete cascade;

create index if not exists conversas_memoria_workspace_session_idx
  on public.conversas_memoria (workspace_id, session_id, is_summary, created_at desc);

update public.conversas_memoria cm
set workspace_id = ac.workspace_id
from public.agent_configs ac
where cm.workspace_id is null
  and ac.workspace_id is not null
  and cm.session_id like ac.instance || '_%';

update public.conversas_memoria cm
set workspace_id = wi.workspace_id
from public.whatsapp_instances wi
where cm.workspace_id is null
  and wi.workspace_id is not null
  and cm.session_id like wi.instance_name || '_%';

create index if not exists conversation_session_state_lookup_idx
  on public.conversation_session_state (workspace_id, session_id, state_type, expires_at);

alter table public.conversation_session_state enable row level security;

drop policy if exists "workspace members manage session state" on public.conversation_session_state;
create policy "workspace members manage session state"
  on public.conversation_session_state
  for all
  using (
    exists (
      select 1
      from public.workspace_members wm
      where wm.workspace_id = conversation_session_state.workspace_id
        and wm.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1
      from public.workspace_members wm
      where wm.workspace_id = conversation_session_state.workspace_id
        and wm.user_id = auth.uid()
    )
  );

drop function if exists public.memory_already_exists(vector, text, double precision);

create or replace function public.memory_already_exists(
  query_embedding vector,
  p_workspace_id uuid,
  p_session_id text,
  similarity_threshold double precision default 0.95
)
returns boolean
language sql
stable
set search_path to 'public', 'pg_temp'
as $function$
  select exists (
    select 1
    from public.customer_memory_vectors
    where workspace_id = p_workspace_id
      and session_id = p_session_id
      and (1 - (embedding <=> query_embedding)) >= similarity_threshold
    limit 1
  );
$function$;

drop function if exists public.match_customer_memories(vector, text, uuid, integer, double precision);

create or replace function public.match_customer_memories(
  query_embedding vector,
  p_session_id text,
  p_workspace_id uuid,
  match_count integer default 5,
  min_similarity double precision default 0.70
)
returns table(
  id uuid,
  workspace_id uuid,
  session_id text,
  content text,
  memory_type text,
  metadata jsonb,
  importance integer,
  similarity double precision
)
language sql
stable
set search_path to 'public', 'pg_temp'
as $function$
  select
    cmv.id,
    cmv.workspace_id,
    cmv.session_id,
    cmv.content,
    cmv.memory_type,
    cmv.metadata,
    cmv.importance,
    (1 - (cmv.embedding <=> query_embedding))::float as similarity
  from public.customer_memory_vectors cmv
  where cmv.workspace_id = p_workspace_id
    and cmv.session_id = p_session_id
    and (1 - (cmv.embedding <=> query_embedding)) >= min_similarity
  order by
    cmv.importance desc,
    cmv.embedding <=> query_embedding
  limit match_count;
$function$;

create index if not exists customer_memory_vectors_scope_idx
  on public.customer_memory_vectors (workspace_id, session_id, memory_type, importance desc);

-- Choose one vector index type after confirming pgvector version/support.
-- HNSW is preferred for pgvector >= 0.5.
create index if not exists customer_memory_vectors_embedding_idx
  on public.customer_memory_vectors
  using hnsw (embedding vector_cosine_ops);

-- RLS hardening template for existing workspace-scoped tables.
-- Do not enable blindly if the frontend still uses anon access without auth.
-- Repeat only after confirming the panel uses authenticated users and workspace_members.
/*
alter table public.appointments enable row level security;
drop policy if exists "workspace members manage appointments" on public.appointments;
create policy "workspace members manage appointments"
  on public.appointments
  for all
  using (exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = appointments.workspace_id
      and wm.user_id = auth.uid()
  ))
  with check (exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = appointments.workspace_id
      and wm.user_id = auth.uid()
  ));

-- Apply the same pattern to:
-- agent_configs, whatsapp_instances, workspace_products, restaurant_orders,
-- order_status_notifications, delayed_queue, availability_slots, business_images.
*/
