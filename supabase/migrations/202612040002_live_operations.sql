alter table public.orders add column if not exists completed_at timestamptz;
alter table public.inventory_items add column if not exists available boolean not null default true;

-- Representative ingredients let stock availability hide affected dishes. Add or edit
-- these links to match the restaurant's actual recipes.
insert into public.inventory_items(branch_id,name,unit,quantity,low_stock_threshold)
select '00000000-0000-0000-0000-000000000001',x.name,x.unit,x.quantity,x.threshold
from (values ('Pork belly','kg',18::numeric,3::numeric),('Beef shank','kg',12,2),('Chicken','kg',16,3),('Fresh fish','kg',8,2),('Pandan leaves','bundle',8,2)) x(name,unit,quantity,threshold)
on conflict(branch_id,name) do nothing;
insert into public.product_ingredients(product_id,inventory_item_id,quantity_per_product)
select p.id,i.id,1 from public.products p join public.inventory_items i on i.branch_id='00000000-0000-0000-0000-000000000001'
where (p.name='Smoked Adobo' and i.name='Pork belly') or (p.name='Sizzling Sisig' and i.name='Pork belly')
 or (p.name='Kare-kare' and i.name='Beef shank') or (p.name='Chicken Inasal' and i.name='Chicken')
 or (p.name='Kinilaw' and i.name='Fresh fish') or (p.name='Pandan Leche Flan' and i.name='Pandan leaves')
on conflict do nothing;

drop policy if exists "cashiers update inventory availability" on public.inventory_items;
create policy "cashiers update inventory availability" on public.inventory_items for update to authenticated
using (public.current_role() in ('admin','manager','cashier')) with check (public.current_role() in ('admin','manager','cashier'));

create or replace function public.update_pos_order_type(p_order_id uuid,p_order_type public.order_type,p_table_id uuid default null)
returns void language plpgsql security invoker set search_path=public as $$
declare old_table uuid; branch uuid; current_status public.order_status;
begin
 select table_id,branch_id,status into old_table,branch,current_status from public.orders where id=p_order_id for update;
 if not found then raise exception 'Order not found'; end if;
 if current_status in ('completed','cancelled') then raise exception 'Closed orders cannot be changed'; end if;
 if p_order_type='dine_in' then
   if p_table_id is null then raise exception 'Choose a table for dine-in'; end if;
   if p_table_id is distinct from old_table then
     update public.dining_tables set status='occupied' where id=p_table_id and branch_id=branch and status='available';
     if not found then raise exception 'That table is no longer available'; end if;
   end if;
 else
   p_table_id:=null;
 end if;
 update public.orders set order_type=p_order_type,table_id=p_table_id,updated_at=now() where id=p_order_id;
 if old_table is not null and old_table is distinct from p_table_id and not exists(select 1 from public.orders where table_id=old_table and id<>p_order_id and status not in ('completed','cancelled')) then
   update public.dining_tables set status='available' where id=old_table;
 end if;
end; $$;
grant execute on function public.update_pos_order_type(uuid,public.order_type,uuid) to authenticated;
do $$
declare t text;
begin
 foreach t in array array['products','categories','dining_tables','orders','order_items','inventory_items','product_ingredients'] loop
   begin execute format('alter publication supabase_realtime add table public.%I',t);
   exception when duplicate_object then null; end;
 end loop;
end $$;


drop policy if exists "staff update dining tables" on public.dining_tables;
create policy "staff update dining tables" on public.dining_tables for update to authenticated
using (public.current_role() in ('admin','manager','cashier')) with check (public.current_role() in ('admin','manager','cashier'));
drop policy if exists "managers update menu products" on public.products;
create policy "managers update menu products" on public.products for update to authenticated
using (public.current_role() in ('admin','manager')) with check (public.current_role() in ('admin','manager'));
drop policy if exists "staff read recipes" on public.product_ingredients;
create policy "staff read recipes" on public.product_ingredients for select to authenticated using (public.current_role() in ('admin','manager','cashier','kitchen'));
create or replace function public.update_pos_order_status(p_order_id uuid,p_status public.order_status)
returns void language plpgsql security invoker set search_path=public as $$
declare old_table uuid;
begin
 if p_status not in ('draft','held','new','accepted','preparing','ready','completed','cancelled') then raise exception 'Invalid order status'; end if;
 update public.orders set status=p_status,updated_at=now(),completed_at=case when p_status='completed' then now() else null end where id=p_order_id returning table_id into old_table;
 if not found then raise exception 'Order not found'; end if;
 if old_table is not null and p_status in ('completed','cancelled') and not exists(select 1 from public.orders where table_id=old_table and id<>p_order_id and status not in ('completed','cancelled')) then
   update public.dining_tables set status='available' where id=old_table;
 end if;
end; $$;
grant execute on function public.update_pos_order_status(uuid,public.order_status) to authenticated;



