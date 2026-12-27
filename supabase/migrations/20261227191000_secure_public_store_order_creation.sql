-- Public storefront order intake is executed only by the server-side service role.
create or replace function public.create_store_order(
  p_product_id uuid,
  p_customer_name text,
  p_customer_email text,
  p_customer_phone text,
  p_delivery_address text,
  p_notes text
)
returns table(order_id uuid, order_number text, total numeric)
language plpgsql
security definer
set search_path = ''
as $$
declare
  product_row record;
  order_row public.cms_orders%rowtype;
begin
  if length(btrim(coalesce(p_customer_name,''))) < 2 or length(p_customer_name) > 160 then
    raise exception 'INVALID_CUSTOMER_NAME';
  end if;
  if length(btrim(coalesce(p_customer_phone,''))) < 7 or length(p_customer_phone) > 40 then
    raise exception 'INVALID_CUSTOMER_PHONE';
  end if;
  if length(coalesce(p_delivery_address,'')) > 300 or length(coalesce(p_notes,'')) > 1000 then
    raise exception 'INVALID_ORDER_DETAILS';
  end if;

  select id,title,sku,price,status,stock_quantity,allow_backorder
  into product_row
  from public.cms_products
  where id=p_product_id and status='active'
  for update;

  if not found then raise exception 'PRODUCT_NOT_AVAILABLE'; end if;
  if product_row.stock_quantity <= 0 and not product_row.allow_backorder then
    raise exception 'PRODUCT_OUT_OF_STOCK';
  end if;

  if product_row.stock_quantity > 0 then
    update public.cms_products
    set stock_quantity=stock_quantity-1, updated_at=now()
    where id=product_row.id;
  end if;

  insert into public.cms_orders(
    customer_name,customer_email,customer_phone,delivery_address,notes,
    subtotal,delivery_fee,total,currency,order_status,payment_status
  ) values (
    btrim(p_customer_name),nullif(btrim(coalesce(p_customer_email,'')),''),btrim(p_customer_phone),
    btrim(coalesce(p_delivery_address,'')),btrim(coalesce(p_notes,'')),
    product_row.price,0,product_row.price,'MZN','pending','unpaid'
  ) returning * into order_row;

  insert into public.cms_order_items(
    order_id,product_id,product_title,sku,quantity,unit_price,line_total
  ) values (
    order_row.id,product_row.id,product_row.title,product_row.sku,1,product_row.price,product_row.price
  );

  return query select order_row.id,order_row.order_number,order_row.total;
end;
$$;

revoke all on function public.create_store_order(uuid,text,text,text,text,text) from public, anon, authenticated;
grant execute on function public.create_store_order(uuid,text,text,text,text,text) to service_role;
