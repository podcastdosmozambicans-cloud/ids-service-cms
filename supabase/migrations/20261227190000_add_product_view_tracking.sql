-- Count unique product impressions by browser and Mozambique day.
alter table public.cms_products
  add column if not exists view_count bigint not null default 0,
  add column if not exists last_viewed_at timestamptz;

create table if not exists public.cms_product_views (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.cms_products(id) on delete cascade,
  visitor_hash text not null,
  view_day date not null,
  created_at timestamptz not null default now(),
  constraint cms_product_views_unique_device_product_day unique (product_id, visitor_hash, view_day)
);

alter table public.cms_product_views enable row level security;
revoke all on table public.cms_product_views from anon, authenticated;
grant all on table public.cms_product_views to service_role;

create or replace function private.increment_product_view_count()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.cms_products
  set view_count = coalesce(view_count, 0) + 1,
      last_viewed_at = now()
  where id = new.product_id
    and status = 'active';
  return new;
end;
$$;

revoke all on function private.increment_product_view_count() from public, anon, authenticated;

drop trigger if exists cms_product_views_increment_count on public.cms_product_views;
create trigger cms_product_views_increment_count
after insert on public.cms_product_views
for each row execute function private.increment_product_view_count();

create index if not exists cms_products_popularity_idx
on public.cms_products (view_count desc, created_at desc)
where status = 'active';

create index if not exists cms_product_views_created_at_idx
on public.cms_product_views (created_at desc);
