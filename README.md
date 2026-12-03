# Saloob POS

A responsive restaurant POS for SALOOB Filipino Kitchen & Table, built with Next.js App Router, TypeScript, Tailwind CSS, Lucide, and Supabase-ready database boundaries.

## Run locally

```bash
npm install
npm run dev
```

The dashboard is usable without credentials using local demo state. For persistence and authentication, create a Supabase project, run `supabase/migrations/202612030001_initial_schema.sql`, then run `supabase/seed.sql` in the SQL editor. After seeding, apply `supabase/migrations/202612040001_pos_order_rpc.sql` and `supabase/migrations/202612040002_live_operations.sql` in order. The latter adds inventory availability and recipe links, order service-type/table synchronization, and adds the subscribed tables to the `supabase_realtime` publication.

Copy `.env.example` to `.env.local` and set:

```env
NEXT_PUBLIC_SUPABASE_URL=
NEXT_PUBLIC_SUPABASE_ANON_KEY=
SUPABASE_SERVICE_ROLE_KEY=
```

Never expose `SUPABASE_SERVICE_ROLE_KEY` in client code. Create authenticated staff users with a `profiles` row and branch assignment so the role-aware RLS policies allow POS access. Realtime subscriptions use the Supabase publication for `products`, `categories`, `dining_tables`, `orders`, `order_items`, `inventory_items`, and `product_ingredients`; the live-operations migration adds these tables to the publication. Review the sample product-to-ingredient links in that migration and adapt them to the restaurant's actual recipes.

## Deploy to Vercel

Import the repository into Vercel, set the two `NEXT_PUBLIC_*` values in Project Settings, and deploy. Apply the SQL migration/seed in Supabase before inviting staff. Run `npm run build` before deployment.

## Verified menu source

The initial menu records and image references are sourced from the public Saloob reference site supplied for this project. Prices are editable in the Menu Management surface and should be reviewed before live service.
