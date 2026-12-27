-- Restore reserved inventory exactly once when a store order is cancelled.
alter table public.cms_orders
  add column if not exists stock_released_at timestamptz;

create or replace function private.release_store_order_stock_on_cancel()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.order_status = 'cancelled'
     and old.order_status is distinct from 'cancelled'
     and new.stock_released_at is null then
    update public.cms_products p
    set stock_quantity = p.stock_quantity + oi.quantity,
        updated_at = now()
    from public.cms_order_items oi
    where oi.order_id = new.id
      and oi.product_id = p.id;
    new.stock_released_at = now();
  end if;
  return new;
end;
$$;

revoke all on function private.release_store_order_stock_on_cancel() from public, anon, authenticated;

drop trigger if exists cms_orders_release_stock_on_cancel on public.cms_orders;
create trigger cms_orders_release_stock_on_cancel
before update of order_status on public.cms_orders
for each row execute function private.release_store_order_stock_on_cancel();
