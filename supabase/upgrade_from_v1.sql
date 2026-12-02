-- Draft v1 -> hardened v2 privileges and schema. For existing installs only.
-- FIRST back up data. Run this transaction, then recreate both functions using their
-- definitions in schema.sql (replace CREATE FUNCTION with CREATE OR REPLACE FUNCTION),
-- and apply the REVOKE/GRANT statements from schema.sql before reopening telemetry.
begin;
alter table public.games add column if not exists enabled boolean not null default true;
alter table public.games add column if not exists per_minute_limit int not null default 2000;
create table if not exists public.ingest_rate(game_id uuid primary key references public.games(id) on delete cascade,bucket timestamptz not null,hits int not null);
alter table public.ingest_rate enable row level security;
revoke all on public.ingest_rate from public,anon,authenticated;
revoke all on function public.ingest(uuid,text,text,text,int,text,int) from public,anon,authenticated;
grant execute on function public.ingest(uuid,text,text,text,int,text,int) to service_role;
create index if not exists heartbeats_seen_idx on public.heartbeats(game_id,seen_at);
create index if not exists purchases_created_idx on public.purchases(game_id,created_at);
commit;
