-- Avoid overlapping authenticated SELECT policies on product categories.
drop policy if exists "Managers and admins manage product categories" on public.cms_product_categories;
create policy "Managers and admins create product categories"
on public.cms_product_categories for insert to authenticated
with check (private.has_cms_role(ARRAY['admin'::text,'manager'::text]));
create policy "Managers and admins update product categories"
on public.cms_product_categories for update to authenticated
using (private.has_cms_role(ARRAY['admin'::text,'manager'::text]))
with check (private.has_cms_role(ARRAY['admin'::text,'manager'::text]));
create policy "Managers and admins delete product categories"
on public.cms_product_categories for delete to authenticated
using (private.has_cms_role(ARRAY['admin'::text,'manager'::text]));
