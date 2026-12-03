create or replace function public.create_pos_order(p_branch_id uuid,p_order_type public.order_type,p_table_id uuid,p_status public.order_status,p_subtotal numeric,p_service_charge numeric,p_total numeric,p_items jsonb)
returns table(id uuid,order_number bigint) language plpgsql security invoker set search_path=public as $$
declare new_id uuid;
begin
 if p_status not in ('new','held') then raise exception 'Orders can only be sent or held from the POS'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Add at least one menu item'; end if;
 if p_order_type='dine_in' then update public.dining_tables set status='occupied' where dining_tables.id=p_table_id and branch_id=p_branch_id and status='available'; if not found then raise exception 'That table is no longer available'; end if; end if;
 insert into public.orders(branch_id,order_type,table_id,status,subtotal,service_charge,total) values(p_branch_id,p_order_type,case when p_order_type='dine_in' then p_table_id else null end,p_status,p_subtotal,p_service_charge,p_total) returning orders.id into new_id;
 insert into public.order_items(order_id,product_id,product_name,unit_price,quantity) select new_id,(item->>'product_id')::uuid,item->>'product_name',(item->>'unit_price')::numeric,(item->>'quantity')::integer from jsonb_array_elements(p_items) item;
 return query select orders.id,orders.order_number from public.orders where orders.id=new_id;
end; $$;
grant execute on function public.create_pos_order(uuid,public.order_type,uuid,public.order_status,numeric,numeric,numeric,jsonb) to authenticated;
