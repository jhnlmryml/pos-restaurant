# Saloob POS

A responsive restaurant POS for SALOOB Filipino Kitchen & Table, built with Next.js App Router, TypeScript, Tailwind CSS, Lucide, and Supabase-ready database boundaries.

## Run locally

```bash
npm install
npm run dev
```

The dashboard is usable without credentials using the verified reference-menu seed data. For persistence and authentication, create a Supabase project, run `supabase/migrations/202612030001_initial_schema.sql`, then run `supabase/seed.sql` in the SQL editor.

Copy `.env.example` to `.env.local` and set:

```env
NEXT_PUBLIC_SUPABASE_URL=
NEXT_PUBLIC_SUPABASE_ANON_KEY=
SUPABASE_SERVICE_ROLE_KEY=
```

Never expose `SUPABASE_SERVICE_ROLE_KEY` in client code. The migration includes normalized entities, constraints, indexes, enums, and role-aware RLS policies for the production integration layer. Connect Realtime subscriptions to `orders`, `payments`, and `dining_tables` when enabling the Supabase data adapter.

## Deploy to Vercel

Import the repository into Vercel, set the two `NEXT_PUBLIC_*` values in Project Settings, and deploy. Apply the SQL migration/seed in Supabase before inviting staff. Run `npm run build` before deployment.

## Verified menu source

The initial menu records and image references are sourced from the public Saloob reference site supplied for this project. Prices are editable in the Menu Management surface and should be reviewed before live service.
