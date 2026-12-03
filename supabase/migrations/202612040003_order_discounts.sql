alter table public.orders
  add column if not exists discount_type text not null default 'none';

create or replace function public.create_pos_order(
  p_branch_id uuid,
  p_order_type public.order_type,
  p_table_id uuid,
  p_status public.order_status,
  p_subtotal numeric,
  p_discount numeric,
  p_discount_type text,
  p_service_charge numeric,
  p_total numeric,
  p_items jsonb
)
returns table(id uuid, order_number bigint)
language plpgsql
security invoker
set search_path=public
as $$
declare
  new_id uuid;
  expected_discount numeric(12,2);
  expected_service numeric(12,2);
begin
  if p_status not in ('new','held') then
    raise exception 'Orders can only be sent or held from the dashboard';
  end if;
  if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then
    raise exception 'Add at least one menu item';
  end if;
  if p_subtotal < 0 or p_discount_type not in ('none','senior','pwd') then
    raise exception 'Invalid order totals or discount type';
  end if;

  expected_discount := round(p_subtotal * case when p_discount_type='none' then 0 else 0.20 end, 2);
  expected_service := round((p_subtotal - expected_discount) * 0.05, 2);
  if p_discount is distinct from expected_discount
    or p_service_charge is distinct from expected_service
    or p_total is distinct from (p_subtotal - expected_discount + expected_service) then
    raise exception 'Order totals do not match the selected discount';
  end if;

  if p_order_type='dine_in' then
    update public.dining_tables
      set status='occupied'
      where dining_tables.id=p_table_id
        and branch_id=p_branch_id
        and status='available';
    if not found then raise exception 'That table is no longer available'; end if;
  end if;

  insert into public.orders(
    branch_id,order_type,table_id,status,subtotal,discount,discount_type,service_charge,total
  ) values (
    p_branch_id,p_order_type,
    case when p_order_type='dine_in' then p_table_id else null end,
    p_status,p_subtotal,expected_discount,p_discount_type,expected_service,
    p_subtotal - expected_discount + expected_service
  ) returning orders.id into new_id;

  insert into public.order_items(order_id,product_id,product_name,unit_price,quantity)
    select new_id,(item->>'product_id')::uuid,item->>'product_name',
      (item->>'unit_price')::numeric,(item->>'quantity')::integer
    from jsonb_array_elements(p_items) item;

  return query
    select orders.id,orders.order_number
    from public.orders
    where orders.id=new_id;
end;
$$;

grant execute on function public.create_pos_order(
  uuid,public.order_type,uuid,public.order_status,numeric,numeric,text,numeric,numeric,jsonb
) to authenticated;
