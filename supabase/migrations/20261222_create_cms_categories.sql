-- Categorias próprias do CMS IDS SERVICE.
-- O acesso é reservado aos administradores verificados pela função privada existente.
create table public.cms_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(btrim(name)) between 1 and 60),
  created_at timestamptz not null default now()
);

create unique index cms_categories_name_lower_uidx
  on public.cms_categories (lower(name));

alter table public.cms_categories enable row level security;

grant select, insert, update, delete on public.cms_categories to authenticated;

create policy "CMS admins can read categories"
  on public.cms_categories for select to authenticated
  using ((select private.is_cms_admin()));

create policy "CMS admins can create categories"
  on public.cms_categories for insert to authenticated
  with check ((select private.is_cms_admin()));

create policy "CMS admins can update categories"
  on public.cms_categories for update to authenticated
  using ((select private.is_cms_admin()))
  with check ((select private.is_cms_admin()));

create policy "CMS admins can delete categories"
  on public.cms_categories for delete to authenticated
  using ((select private.is_cms_admin()));

insert into public.cms_categories (name)
select distinct btrim(category)
from public.cms_articles
where nullif(btrim(category), '') is not null
on conflict do nothing;

insert into public.cms_categories (name) values ('Geral')
on conflict do nothing;
