create extension if not exists pgcrypto with schema extensions;
create table public.staff(user_id uuid primary key references auth.users(id) on delete cascade);
create table public.games(id uuid primary key default gen_random_uuid(), name text not null,key_hash text not null);
create table public.heartbeats(game_id uuid references public.games(id),job_id text,players int check(players between 0 and 1000),seen_at timestamptz default now(),primary key(game_id,job_id));
create table public.purchases(game_id uuid references public.games(id),receipt text,robux int check(robux between 0 and 1000000),created_at timestamptz default now(),primary key(game_id,receipt));
alter table public.staff enable row level security;
alter table public.games enable row level security;
alter table public.heartbeats enable row level security;
alter table public.purchases enable row level security;
revoke all on public.staff,public.games,public.heartbeats,public.purchases from anon,authenticated;
create function public.studio_stats() returns jsonb language plpgsql security definer set search_path='' as $$
begin
if not exists(select 1 from public.staff where user_id=auth.uid()) then raise exception 'Forbidden'; end if;
return coalesce((select jsonb_agg(jsonb_build_object('name',g.name,'online',coalesce((select sum(players) from public.heartbeats where game_id=g.id and seen_at>now()-interval '150 seconds'),0),'servers',(select count(*) from public.heartbeats where game_id=g.id and seen_at>now()-interval '150 seconds'),'robux',coalesce((select sum(robux) from public.purchases where game_id=g.id),0),'today',coalesce((select sum(robux) from public.purchases where game_id=g.id and created_at>=date_trunc('day',now(),'UTC')),0),'sales',(select count(*) from public.purchases where game_id=g.id))) from public.games g),'[]'::jsonb);
end $$;
revoke all on function public.studio_stats() from public,anon;
grant execute on function public.studio_stats() to authenticated;
create function public.ingest(p_game uuid,p_key text,p_kind text,p_job text,p_players int,p_receipt text,p_robux int) returns boolean language plpgsql security definer set search_path='' as $$
begin
if p_key is null or length(p_key)>256 or not exists(select 1 from public.games where id=p_game and key_hash=encode(extensions.digest(p_key,'sha256'),'hex')) then raise exception 'Unauthorized'; end if;
if p_kind='heartbeat' and length(p_job) between 1 and 128 and p_players between 0 and 1000 then
insert into public.heartbeats values(p_game,p_job,p_players,now()) on conflict(game_id,job_id) do update set players=excluded.players,seen_at=now();
elsif p_kind='purchase' and length(p_receipt) between 1 and 128 and p_robux between 0 and 1000000 then
insert into public.purchases(game_id,receipt,robux) values(p_game,p_receipt,p_robux) on conflict do nothing;
else raise exception 'Invalid event'; end if; return true;
end $$;
revoke all on function public.ingest(uuid,text,text,text,int,text,int) from public;
grant execute on function public.ingest(uuid,text,text,text,int,text,int) to anon;
-- insert into public.staff values ('AUTH_USER_UUID');
-- insert into public.games(name,key_hash) values ('Ro-Rilla',encode(extensions.digest('RANDOM_SECRET','sha256'),'hex')) returning id;
