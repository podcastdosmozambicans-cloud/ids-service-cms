alter table public.cms_categories
  add column if not exists image_url text;
