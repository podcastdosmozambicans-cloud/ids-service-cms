create table if not exists public.cms_visitor_events (
  id uuid primary key default gen_random_uuid(),
  visitor_hash text not null,
  page_path text not null,
  visit_day date not null default current_date,
  created_at timestamptz not null default now(),
  constraint cms_visitor_events_daily_unique unique (visitor_hash, page_path, visit_day)
);
create index if not exists cms_visitor_events_day_idx on public.cms_visitor_events (visit_day desc);
alter table public.cms_visitor_events enable row level security;
grant select on public.cms_visitor_events to authenticated;
drop policy if exists "Administrators can read visitor statistics" on public.cms_visitor_events;
create policy "Administrators can read visitor statistics" on public.cms_visitor_events for select to authenticated using (private.has_cms_role(array['admin']));
