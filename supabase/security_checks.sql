-- Run as SQL admin after schema.sql on a test project. Rolls back fixture writes.
begin;
do $$
declare gid uuid:=gen_random_uuid();k text:=repeat('a',64);v bigint;
begin
 if has_function_privilege('anon','public.ingest(uuid,text,text,text,int,text,int)','EXECUTE') then raise exception 'anon ingest exposed'; end if;
 if has_function_privilege('authenticated','public.ingest(uuid,text,text,text,int,text,int)','EXECUTE') then raise exception 'staff ingest exposed'; end if;
 if has_function_privilege('anon','public.studio_stats()','EXECUTE') then raise exception 'anon stats exposed'; end if;
 if has_table_privilege('authenticated','public.games','SELECT') or has_table_privilege('anon','public.purchases','SELECT') then raise exception 'table access exposed'; end if;
 insert into public.games(id,name,key_hash) values(gid,'Security fixture',encode(extensions.digest(k,'sha256'),'hex'));
 begin perform public.ingest(gid,repeat('b',64),'heartbeat','test',10,'',0);raise exception 'wrong key accepted';exception when insufficient_privilege then null;end;
 perform public.ingest(gid,k,'heartbeat','test',10,'',0);
 perform public.ingest(gid,k,'purchase','',0,'receipt-fixture',50);
 perform public.ingest(gid,k,'purchase','',0,'receipt-fixture',50);
 select sum(robux) into v from public.purchases where game_id=gid;if v is distinct from 50 then raise exception 'duplicate receipts counted';end if;
end $$;
rollback;
