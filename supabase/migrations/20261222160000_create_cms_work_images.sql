create table if not exists public.cms_work_images (
  id uuid primary key default gen_random_uuid(),
  work_id uuid not null references public.cms_works(id) on delete cascade,
  image_url text not null,
  alt_text text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);
create index if not exists cms_work_images_work_order_idx
  on public.cms_work_images (work_id, sort_order, created_at);
alter table public.cms_work_images enable row level security;
grant select on public.cms_work_images to anon, authenticated;
grant insert, update, delete on public.cms_work_images to authenticated;
drop policy if exists "Editors and admins manage work gallery images" on public.cms_work_images;
create policy "Editors and admins manage work gallery images"
  on public.cms_work_images for all to authenticated
  using (private.has_cms_role(array['admin','editor']))
  with check (private.has_cms_role(array['admin','editor']));
drop policy if exists "Public can view gallery images of published works" on public.cms_work_images;
create policy "Public can view gallery images of published works"
  on public.cms_work_images for select to anon, authenticated
  using (exists (
    select 1 from public.cms_works w
    where w.id = cms_work_images.work_id
      and w.status = 'published'
      and w.published_at is not null
      and w.published_at <= now()
  ));
