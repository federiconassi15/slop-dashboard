-- Fresh dedicated Supabase project. Run once as project SQL administrator.
create extension if not exists pgcrypto with schema extensions;
create table public.staff(user_id uuid primary key references auth.users(id) on delete cascade);
create table public.games(id uuid primary key default gen_random_uuid(),name text not null check(length(name) between 1 and 100),key_hash text not null check(key_hash ~ '^[0-9a-f]{64}$'),enabled boolean not null default true,per_minute_limit int not null default 2000 check(per_minute_limit between 60 and 100000));
create table public.heartbeats(game_id uuid references public.games(id) on delete cascade,job_id text check(length(job_id) between 1 and 128),players int not null check(players between 0 and 1000),seen_at timestamptz not null default now(),primary key(game_id,job_id));
create table public.purchases(game_id uuid references public.games(id) on delete cascade,receipt text check(length(receipt) between 1 and 128),robux int not null check(robux between 0 and 1000000),created_at timestamptz not null default now(),primary key(game_id,receipt));
create table public.ingest_rate(game_id uuid primary key references public.games(id) on delete cascade,bucket timestamptz not null,hits int not null);
create index heartbeats_seen_idx on public.heartbeats(game_id,seen_at);
create index purchases_created_idx on public.purchases(game_id,created_at);
alter table public.staff enable row level security;
alter table public.games enable row level security;
alter table public.heartbeats enable row level security;
alter table public.purchases enable row level security;
alter table public.ingest_rate enable row level security;
revoke all on public.staff,public.games,public.heartbeats,public.purchases,public.ingest_rate from public,anon,authenticated;
create function public.studio_stats() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if auth.uid() is null or not exists(select 1 from public.staff where user_id=auth.uid()) then raise exception 'Forbidden' using errcode='42501'; end if;
 select jsonb_build_object(
 'games',coalesce((select jsonb_agg(jsonb_build_object('id',g.id,'name',g.name,'enabled',g.enabled,'online',coalesce((select sum(h.players) from public.heartbeats h where h.game_id=g.id and h.seen_at>now()-interval '150 seconds'),0),'servers',(select count(*) from public.heartbeats h where h.game_id=g.id and h.seen_at>now()-interval '150 seconds'),'last_seen',(select max(h.seen_at) from public.heartbeats h where h.game_id=g.id),'robux',coalesce((select sum(p.robux) from public.purchases p where p.game_id=g.id),0),'today',coalesce((select sum(p.robux) from public.purchases p where p.game_id=g.id and p.created_at>=date_trunc('day',now(),'UTC')),0),'sales',(select count(*) from public.purchases p where p.game_id=g.id)) order by g.name) from public.games g),'[]'::jsonb),
 'daily',coalesce((select jsonb_agg(jsonb_build_object('day',to_char(d.day,'YYYY-MM-DD'),'robux',coalesce((select sum(p.robux) from public.purchases p where p.created_at>=d.day at time zone 'UTC' and p.created_at<(d.day+interval '1 day') at time zone 'UTC'),0)) order by d.day) from generate_series(date_trunc('day',now() at time zone 'UTC')-interval '13 days',date_trunc('day',now() at time zone 'UTC'),interval '1 day') d(day)),'[]'::jsonb),
 'as_of',now()) into result;
 return result;
end $$;
revoke all on function public.studio_stats() from public,anon,authenticated;
grant execute on function public.studio_stats() to authenticated;
create function public.ingest(p_game uuid,p_key text,p_kind text,p_job text,p_players int,p_receipt text,p_robux int) returns boolean language plpgsql security definer set search_path='' as $$
declare cap int; n int; current_bucket timestamptz:=date_trunc('minute',now());
begin
 if p_key is null or p_key !~ '^[0-9a-f]{64}$' then raise exception 'Unauthorized' using errcode='42501'; end if;
 select per_minute_limit into cap from public.games where id=p_game and enabled and key_hash=encode(extensions.digest(p_key,'sha256'),'hex');
 if cap is null then raise exception 'Unauthorized' using errcode='42501'; end if;
 if not coalesce((p_kind='heartbeat' and length(p_job) between 1 and 128 and p_players between 0 and 1000) or (p_kind='purchase' and length(p_receipt) between 1 and 128 and p_robux between 0 and 1000000),false) then raise exception 'Invalid event' using errcode='22023'; end if;
 insert into public.ingest_rate(game_id,bucket,hits) values(p_game,current_bucket,1)
 on conflict(game_id) do update set hits=case when public.ingest_rate.bucket=excluded.bucket then public.ingest_rate.hits+1 else 1 end,bucket=excluded.bucket returning hits into n;
 if n>cap then raise exception 'Rate limit' using errcode='P0001'; end if;
 if p_kind='heartbeat' then
  insert into public.heartbeats values(p_game,p_job,p_players,now()) on conflict(game_id,job_id) do update set players=excluded.players,seen_at=now();
 else
  insert into public.purchases(game_id,receipt,robux) values(p_game,p_receipt,p_robux) on conflict do nothing;
 end if;
 return true;
end $$;
revoke all on function public.ingest(uuid,text,text,text,int,text,int) from public,anon,authenticated;
grant execute on function public.ingest(uuid,text,text,text,int,text,int) to service_role;
-- Staff enrollment: insert into public.staff(user_id) values ('AUTH_USER_UUID');
-- Use tools/register_game.py to create a game UUID and hashed secret registration.
