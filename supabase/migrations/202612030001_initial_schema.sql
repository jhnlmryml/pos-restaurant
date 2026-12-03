create extension if not exists pgcrypto;

create type public.user_role as enum ('admin','manager','cashier','kitchen');
create type public.order_type as enum ('dine_in','takeout','delivery');
create type public.order_status as enum ('draft','held','new','accepted','preparing','ready','completed','cancelled');
create type public.payment_method as enum ('cash','gcash','card');
create type public.table_status as enum ('available','occupied','reserved','cleaning');

create table public.branches (id uuid primary key default gen_random_uuid(), name text not null, address text, created_at timestamptz not null default now());
create table public.profiles (id uuid primary key references auth.users(id) on delete cascade, full_name text not null, role public.user_role not null default 'cashier', branch_id uuid references public.branches(id), created_at timestamptz not null default now());
create table public.categories (id uuid primary key default gen_random_uuid(), name text not null unique, sort_order int not null default 0, active boolean not null default true);
create table public.products (id uuid primary key default gen_random_uuid(), category_id uuid not null references public.categories(id), name text not null, description text, price numeric(12,2) not null check (price >= 0), image_url text, available boolean not null default true, track_stock boolean not null default false, created_at timestamptz not null default now());
create table public.dining_tables (id uuid primary key default gen_random_uuid(), branch_id uuid not null references public.branches(id), table_number text not null, seats int not null default 2 check (seats > 0), status public.table_status not null default 'available', unique(branch_id, table_number));
create table public.orders (id uuid primary key default gen_random_uuid(), order_number bigint generated always as identity unique, branch_id uuid not null references public.branches(id), created_by uuid references public.profiles(id), order_type public.order_type not null, table_id uuid references public.dining_tables(id), customer_name text, status public.order_status not null default 'draft', subtotal numeric(12,2) not null default 0, service_charge numeric(12,2) not null default 0, tax numeric(12,2) not null default 0, discount numeric(12,2) not null default 0, total numeric(12,2) not null default 0, notes text, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), check (order_type <> 'dine_in' or table_id is not null));
create table public.order_items (id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders(id) on delete cascade, product_id uuid not null references public.products(id), product_name text not null, unit_price numeric(12,2) not null check (unit_price >= 0), quantity int not null check (quantity > 0), notes text);
create table public.payments (id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders(id), method public.payment_method not null, amount numeric(12,2) not null check (amount > 0), reference text, change_amount numeric(12,2) not null default 0 check (change_amount >= 0), paid_at timestamptz not null default now(), unique(order_id, method, reference));
create table public.inventory_items (id uuid primary key default gen_random_uuid(), branch_id uuid not null references public.branches(id), name text not null, unit text not null, quantity numeric(12,3) not null default 0 check (quantity >= 0), low_stock_threshold numeric(12,3) not null default 0 check (low_stock_threshold >= 0), updated_at timestamptz not null default now(), unique(branch_id,name));
create table public.inventory_movements (id uuid primary key default gen_random_uuid(), inventory_item_id uuid not null references public.inventory_items(id), quantity_delta numeric(12,3) not null, reason text not null, order_id uuid references public.orders(id), created_by uuid references public.profiles(id), created_at timestamptz not null default now());
create table public.product_ingredients (product_id uuid not null references public.products(id) on delete cascade, inventory_item_id uuid not null references public.inventory_items(id) on delete cascade, quantity_per_product numeric(12,3) not null check (quantity_per_product > 0), primary key(product_id, inventory_item_id));
create table public.restaurant_settings (branch_id uuid primary key references public.branches(id) on delete cascade, service_charge_rate numeric(5,4) not null default .05, tax_rate numeric(5,4) not null default 0, currency text not null default 'PHP', updated_at timestamptz not null default now());

create index orders_branch_status_idx on public.orders(branch_id,status,created_at desc);
create index order_items_order_idx on public.order_items(order_id);
create index payments_order_idx on public.payments(order_id);
create index inventory_movements_item_idx on public.inventory_movements(inventory_item_id,created_at desc);

alter table public.profiles enable row level security; alter table public.branches enable row level security; alter table public.categories enable row level security; alter table public.products enable row level security; alter table public.dining_tables enable row level security; alter table public.orders enable row level security; alter table public.order_items enable row level security; alter table public.payments enable row level security; alter table public.inventory_items enable row level security; alter table public.inventory_movements enable row level security; alter table public.product_ingredients enable row level security; alter table public.restaurant_settings enable row level security;
create or replace function public.current_role() returns public.user_role language sql stable security definer set search_path=public as $$ select role from public.profiles where id=auth.uid() $$;
create policy "authenticated staff read" on public.branches for select to authenticated using (true);
create policy "staff read catalog" on public.categories for select to authenticated using (true);
create policy "staff read products" on public.products for select to authenticated using (true);
create policy "staff read tables" on public.dining_tables for select to authenticated using (true);
create policy "staff manage orders" on public.orders for all to authenticated using (public.current_role() in ('admin','manager','cashier','kitchen')) with check (public.current_role() in ('admin','manager','cashier','kitchen'));
create policy "staff manage order items" on public.order_items for all to authenticated using (true) with check (true);
create policy "staff manage payments" on public.payments for all to authenticated using (public.current_role() in ('admin','manager','cashier')) with check (public.current_role() in ('admin','manager','cashier'));
create policy "operations read inventory" on public.inventory_items for select to authenticated using (public.current_role() in ('admin','manager','cashier','kitchen'));
create policy "managers manage inventory" on public.inventory_items for all to authenticated using (public.current_role() in ('admin','manager')) with check (public.current_role() in ('admin','manager'));
create policy "managers manage recipes" on public.product_ingredients for all to authenticated using (public.current_role() in ('admin','manager')) with check (public.current_role() in ('admin','manager'));
create policy "staff read settings" on public.restaurant_settings for select to authenticated using (true);
create policy "managers manage settings" on public.restaurant_settings for all to authenticated using (public.current_role() in ('admin','manager')) with check (public.current_role() in ('admin','manager'));

insert into public.branches (id,name,address) values ('00000000-0000-0000-0000-000000000001','Main Branch','Manila, Philippines') on conflict do nothing;
insert into public.categories (name,sort_order) values ('Small plates',1),('From the fire',2),('House favorites',3),('Sweets',4),('Drinks',5) on conflict do nothing;
insert into public.dining_tables (branch_id,table_number,seats) select '00000000-0000-0000-0000-000000000001', 'Table '||lpad(i::text,2,'0'), case when i<5 then 2 else 4 end from generate_series(1,12) i on conflict do nothing;
insert into public.restaurant_settings(branch_id) values ('00000000-0000-0000-0000-000000000001') on conflict do nothing;
