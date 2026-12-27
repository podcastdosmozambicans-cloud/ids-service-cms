-- IDS SERVICE Loja CMS: catálogo, stock, encomendas e pagamentos (preparação PaySuite)
create table if not exists public.cms_product_categories (
 id uuid primary key default gen_random_uuid(),
 name text not null unique check(length(btrim(name)) between 1 and 60),
 description text not null default '',
 created_at timestamptz not null default now()
);
alter table public.cms_products add column if not exists sku text;
alter table public.cms_products add column if not exists category_id uuid references public.cms_product_categories(id) on delete set null;
alter table public.cms_products add column if not exists stock_quantity integer not null default 0 check(stock_quantity >= 0);
alter table public.cms_products add column if not exists allow_backorder boolean not null default false;
alter table public.cms_products add column if not exists weight_grams integer check(weight_grams is null or weight_grams >= 0);
create unique index if not exists cms_products_sku_unique on public.cms_products(sku) where sku is not null and btrim(sku)<>'';
create table if not exists public.cms_store_settings (
 id boolean primary key default true check(id=true),
 store_name text not null default 'IDS SERVICE',
 currency text not null default 'MZN' check(currency='MZN'),
 sales_enabled boolean not null default false,
 payment_provider text not null default 'manual' check(payment_provider in ('manual','paysuite')),
 payment_methods jsonb not null default '[]'::jsonb,
 estimated_fee_percent numeric(6,3) not null default 0 check(estimated_fee_percent between 0 and 100),
 estimated_fee_fixed numeric(12,2) not null default 0 check(estimated_fee_fixed>=0),
 updated_at timestamptz not null default now()
);
insert into public.cms_store_settings(id) values(true) on conflict(id) do nothing;
create table if not exists public.cms_orders (
 id uuid primary key default gen_random_uuid(),
 order_number text not null unique default ('IDS-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,12))),
 customer_name text not null, customer_email text, customer_phone text not null,
 delivery_address text not null default '', notes text not null default '',
 subtotal numeric(12,2) not null check(subtotal>=0), delivery_fee numeric(12,2) not null default 0 check(delivery_fee>=0),
 total numeric(12,2) not null check(total>=0), currency text not null default 'MZN' check(currency='MZN'),
 order_status text not null default 'pending' check(order_status in ('pending','confirmed','processing','shipped','completed','cancelled')),
 payment_status text not null default 'unpaid' check(payment_status in ('unpaid','pending','paid','failed','refunded')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.cms_order_items (
 id uuid primary key default gen_random_uuid(), order_id uuid not null references public.cms_orders(id) on delete cascade,
 product_id uuid references public.cms_products(id) on delete set null, product_title text not null, sku text,
 quantity integer not null check(quantity>0), unit_price numeric(12,2) not null check(unit_price>=0),
 line_total numeric(12,2) not null check(line_total>=0), created_at timestamptz not null default now()
);
create table if not exists public.cms_payments (
 id uuid primary key default gen_random_uuid(), order_id uuid not null references public.cms_orders(id) on delete cascade,
 provider text not null default 'manual' check(provider in ('manual','paysuite')), method text not null default 'unknown',
 amount numeric(12,2) not null check(amount>=0), currency text not null default 'MZN' check(currency='MZN'),
 status text not null default 'pending' check(status in ('pending','succeeded','failed','cancelled','refunded')),
 provider_transaction_id text, provider_reference text, idempotency_key text not null unique,
 provider_payload jsonb not null default '{}'::jsonb, verified_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create unique index if not exists cms_payments_provider_tx_unique on public.cms_payments(provider,provider_transaction_id) where provider_transaction_id is not null;
create index if not exists cms_orders_created_at_idx on public.cms_orders(created_at desc);
create index if not exists cms_order_items_order_idx on public.cms_order_items(order_id);
create index if not exists cms_payments_order_idx on public.cms_payments(order_id);
alter table public.cms_product_categories enable row level security;
alter table public.cms_store_settings enable row level security;
alter table public.cms_orders enable row level security;
alter table public.cms_order_items enable row level security;
alter table public.cms_payments enable row level security;
drop policy if exists "Public read product categories" on public.cms_product_categories;
create policy "Public read product categories" on public.cms_product_categories for select to anon, authenticated using(true);
drop policy if exists "CMS admins manage product categories" on public.cms_product_categories;
create policy "CMS admins manage product categories" on public.cms_product_categories for all to authenticated using(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email'))) with check(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email')));
drop policy if exists "CMS admins manage store settings" on public.cms_store_settings;
create policy "CMS admins manage store settings" on public.cms_store_settings for all to authenticated using(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email'))) with check(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email')));
drop policy if exists "CMS admins manage orders" on public.cms_orders;
create policy "CMS admins manage orders" on public.cms_orders for all to authenticated using(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email'))) with check(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email')));
drop policy if exists "CMS admins manage order items" on public.cms_order_items;
create policy "CMS admins manage order items" on public.cms_order_items for all to authenticated using(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email'))) with check(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email')));
drop policy if exists "CMS admins manage payments" on public.cms_payments;
create policy "CMS admins manage payments" on public.cms_payments for all to authenticated using(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email'))) with check(exists(select 1 from public.cms_admins a where a.email=lower(auth.jwt()->>'email')));
