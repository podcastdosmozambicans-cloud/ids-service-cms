-- The CMS "Gestor — apenas Vendas" role can manage catalogue categories and orders.
-- Store configuration and payment records remain administrator-only.
drop policy if exists "CMS admins manage orders" on public.cms_orders;
create policy "Managers and admins manage store orders"
on public.cms_orders for all to authenticated
using (private.has_cms_role(ARRAY['admin'::text,'manager'::text]))
with check (private.has_cms_role(ARRAY['admin'::text,'manager'::text]));

drop policy if exists "CMS admins manage order items" on public.cms_order_items;
create policy "Managers and admins manage store order items"
on public.cms_order_items for all to authenticated
using (private.has_cms_role(ARRAY['admin'::text,'manager'::text]))
with check (private.has_cms_role(ARRAY['admin'::text,'manager'::text]));

drop policy if exists "CMS admins insert product categories" on public.cms_product_categories;
drop policy if exists "CMS admins update product categories" on public.cms_product_categories;
drop policy if exists "CMS admins delete product categories" on public.cms_product_categories;
create policy "Managers and admins manage product categories"
on public.cms_product_categories for all to authenticated
using (private.has_cms_role(ARRAY['admin'::text,'manager'::text]))
with check (private.has_cms_role(ARRAY['admin'::text,'manager'::text]));
