-- Clasificación de ¿De qué película es? Vive en el proyecto de Supabase «FootballVerdict», en un esquema propio
-- que la API no expone: desde fuera solo se puede entrar por las tres funciones fm_*.
-- No se guarda correo, IP ni ningún otro dato: solo un código al azar, un apodo, el idioma, el día y los puntos.
-- Cada idioma tiene su clasificación, porque las frases del día no son las mismas.
create schema films;
revoke all on schema films from public;

create table films.player(
  code uuid primary key,
  name text not null,
  renames int not null default 0,
  created timestamptz not null default now());
create unique index player_name on films.player(lower(name));
create index player_created on films.player(created);

create table films.result(
  code uuid not null references films.player on delete cascade,
  lang text not null check(lang in ('en','es')),
  day int not null,              -- días desde el 28-12-2026
  points int[] not null,
  total int not null,
  primary key(code,lang,day));
create index result_day on films.result(lang,day,total desc);
alter table films.player enable row level security;
alter table films.result enable row level security;

-- Devuelve el apodo limpio, o null si no vale.
create function films.clean(p text) returns text language plpgsql immutable set search_path='' as $$
declare n text:=btrim(regexp_replace(coalesce(p,''),'\s+',' ','g')); k text; w text;
begin
  if n !~ '^[A-Za-z0-9ÁÉÍÓÚÜÑÇÀÈÌÒÙÂÊÎÔÛÄËÏÖáéíóúüñçàèìòùâêîôûäëïö ._''-]{2,20}$' or n !~ '[A-Za-zÁÉÍÓÚÑáéíóúñ]' then return null; end if;
  k:=translate(lower(n),'áéíóúüñçàèìòùâêîôûäëïö013457','aeiouuncaeiouaeiouaeiooieast');
  foreach w in array regexp_split_to_array(k,'[^a-z]+') loop
    if w = any(array['ass','cum','tit','tits','fag','sex','sexo','puta','puto','putas','putos','culo','polla','pollas','cono','mear','caca','pis','nazi','kkk','rape','coon','spic','kike','paki','admin']) then return null; end if;
  end loop;
  k:=regexp_replace(k,'[^a-z]','','g');
  if k ~ '(fuck|shit|cunt|bitch|nigg|faggot|whore|slut|wank|dickhead|asshole|arsehole|bastard|penis|vagina|porn|hitler|retard|pedo(ph|f)il|rapist|gilipoll|cabron|maricon|zorra|follar|mierda|joder|hijodep|putain|merde|subnormal|violador|sudaca|chupap|terroris|irreflection|iramala)' then return null; end if;
  return n;
end $$;

create function films.board(p_code uuid,p_lang text,p_day int) returns jsonb language sql stable set search_path='' as $$
  with d as (select r.code,r.total,rank() over(order by r.total desc) pos from films.result r where r.lang=p_lang and r.day=p_day),
       a as (select x.*,rank() over(order by x.total desc) pos from (select code,sum(total)::int total,count(*)::int days from films.result where lang=p_lang group by code) x)
  select jsonb_build_object(
    'name',(select name from films.player where code=p_code),
    'day',jsonb_build_object('n',(select count(*) from d),'rows',(select coalesce(jsonb_agg(jsonb_build_object('pos',q.pos,'name',q.name,'total',q.total,'me',q.me) order by q.pos,q.me desc,q.name),'[]') from
      (select d.pos,p.name,d.total,d.code=p_code me from d join films.player p using(code) order by d.code=p_code desc,d.pos,p.name limit 11) q)),
    'all',jsonb_build_object('n',(select count(*) from a),'rows',(select coalesce(jsonb_agg(jsonb_build_object('pos',q.pos,'name',q.name,'total',q.total,'days',q.days,'me',q.me) order by q.pos,q.me desc,q.name),'[]') from
      (select a.pos,p.name,a.total,a.days,a.code=p_code me from a join films.player p using(code) order by a.code=p_code desc,a.pos,p.name limit 11) q)))
$$;

-- Apunta el resultado del día. Solo cuenta el primero de cada jugador.
create function public.fm_submit(p_code uuid,p_name text,p_lang text,p_day int,p_points int[]) returns jsonb language plpgsql security definer set search_path='' as $$
declare n text; b text; i int:=1; d0 constant date:='2026-12-28';
begin
  if p_code is null or p_day is null or p_lang is null or p_lang not in ('en','es') or p_points is null or array_ndims(p_points)<>1 or cardinality(p_points)<>5
     or exists(select 1 from unnest(p_points) x where x is null or x not in (0,25,50,75,100))
  then raise exception 'bad result' using errcode='22023'; end if;
  -- el día tiene que ser hoy en algún lugar del mundo
  if d0+p_day not between ((now() at time zone 'utc')-interval '12 hours')::date and ((now() at time zone 'utc')+interval '14 hours')::date
  then raise exception 'wrong day' using errcode='22023'; end if;
  if not exists(select 1 from films.player where code=p_code) then
    if (select count(*) from films.player where created>now()-interval '1 hour')>=500 then raise exception 'too many new players' using errcode='54000'; end if;
    b:=coalesce(films.clean(p_name),case p_lang when 'es' then 'Cinéfilo Errante' else 'Lost Projectionist' end); n:=b;
    loop
      begin
        insert into films.player(code,name) values(p_code,n); exit;
      exception when unique_violation then
        if exists(select 1 from films.player where code=p_code) then exit; end if;
        i:=i+1; n:=left(b,15)||' '||i;
        if i>50 then n:=left(b,12)||' '||(1000+floor(random()*9000))::int; end if;
        if i>60 then raise; end if;
      end;
    end loop;
  end if;
  insert into films.result(code,lang,day,points,total) values(p_code,p_lang,p_day,p_points,(select sum(x) from unnest(p_points) x)) on conflict do nothing;
  return films.board(p_code,p_lang,p_day);
end $$;

create function public.fm_board(p_code uuid,p_lang text,p_day int) returns jsonb language sql stable security definer set search_path='' as $$ select films.board(p_code,p_lang,p_day) $$;

create function public.fm_rename(p_code uuid,p_name text) returns jsonb language plpgsql security definer set search_path='' as $$
declare n text:=films.clean(p_name);
begin
  if n is null then return '{"error":"bad"}'; end if;
  update films.player set name=n,renames=renames+1 where code=p_code and renames<30;
  if not found then return '{"error":"no"}'; end if;
  return jsonb_build_object('name',n);
exception when unique_violation then return '{"error":"taken"}';
end $$;

revoke all on all functions in schema films from public;
revoke all on function public.fm_submit(uuid,text,text,int,int[]),public.fm_board(uuid,text,int),public.fm_rename(uuid,text) from public;
grant execute on function public.fm_submit(uuid,text,text,int,int[]),public.fm_board(uuid,text,int),public.fm_rename(uuid,text) to anon,authenticated;
