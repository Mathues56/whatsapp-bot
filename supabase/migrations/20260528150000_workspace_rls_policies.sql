-- Workspace-scoped RLS policies for tables used by the WhatsApp agent.
-- Backend service_role bypasses RLS. Authenticated panel users must belong to
-- public.workspace_members for the row workspace.

alter table public.appointments enable row level security;
alter table public.agent_configs enable row level security;
alter table public.whatsapp_instances enable row level security;
alter table public.workspace_products enable row level security;
alter table public.restaurant_orders enable row level security;
alter table public.order_status_notifications enable row level security;
alter table public.delayed_queue enable row level security;
alter table public.availability_slots enable row level security;
alter table public.business_images enable row level security;
alter table public.customer_memory_vectors enable row level security;
alter table public.conversas_memoria enable row level security;

alter table public.delayed_queue
  add column if not exists workspace_id uuid references public.workspaces(id) on delete cascade,
  add column if not exists scheduled_for timestamptz;

update public.delayed_queue dq
set workspace_id = wi.workspace_id
from public.whatsapp_instances wi
where dq.workspace_id is null
  and dq.instance = wi.instance_name;

update public.delayed_queue
set scheduled_for = coalesce(scheduled_for, agendado_para, created_at)
where scheduled_for is null;

drop policy if exists "workspace members manage appointments" on public.appointments;
create policy "workspace members manage appointments"
  on public.appointments for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = appointments.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = appointments.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage agent configs" on public.agent_configs;
create policy "workspace members manage agent configs"
  on public.agent_configs for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = agent_configs.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = agent_configs.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage whatsapp instances" on public.whatsapp_instances;
create policy "workspace members manage whatsapp instances"
  on public.whatsapp_instances for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = whatsapp_instances.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = whatsapp_instances.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage products" on public.workspace_products;
create policy "workspace members manage products"
  on public.workspace_products for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = workspace_products.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = workspace_products.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage restaurant orders" on public.restaurant_orders;
create policy "workspace members manage restaurant orders"
  on public.restaurant_orders for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = restaurant_orders.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = restaurant_orders.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage order notifications" on public.order_status_notifications;
create policy "workspace members manage order notifications"
  on public.order_status_notifications for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = order_status_notifications.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = order_status_notifications.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage delayed queue" on public.delayed_queue;
create policy "workspace members manage delayed queue"
  on public.delayed_queue for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = delayed_queue.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = delayed_queue.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage availability slots" on public.availability_slots;
create policy "workspace members manage availability slots"
  on public.availability_slots for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = availability_slots.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = availability_slots.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage business images" on public.business_images;
create policy "workspace members manage business images"
  on public.business_images for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = business_images.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = business_images.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage customer memory vectors" on public.customer_memory_vectors;
create policy "workspace members manage customer memory vectors"
  on public.customer_memory_vectors for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = customer_memory_vectors.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = customer_memory_vectors.workspace_id and wm.user_id = auth.uid()));

drop policy if exists "workspace members manage conversas memoria" on public.conversas_memoria;
create policy "workspace members manage conversas memoria"
  on public.conversas_memoria for all
  using (exists (select 1 from public.workspace_members wm where wm.workspace_id = conversas_memoria.workspace_id and wm.user_id = auth.uid()))
  with check (exists (select 1 from public.workspace_members wm where wm.workspace_id = conversas_memoria.workspace_id and wm.user_id = auth.uid()));
