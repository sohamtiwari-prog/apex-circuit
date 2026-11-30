-- Apex Circuit: the shared track gallery (Supabase). Tracks people built in
-- the track builder and shared, with likes, how often each has been raced,
-- and the track of the week. Laps on shared tracks go to the same laps
-- table as everything else (server/leaderboard.sql), so each one has its
-- own leaderboard.
--
-- Paste all of this into the Supabase project's SQL Editor and press Run,
-- once (after leaderboard.sql). It's safe to run again.
--
--   shared_tracks  one row per track (its code, name, who shared it).
--                  Tick "hidden" in Table Editor to take one down.
--   track_likes    who likes what (one like per player per track).
-- As with the laps, the game can't touch the tables: only the functions.

create table if not exists public.shared_tracks (
  id          text primary key,                 -- "my_..." (from the track's shape)
  code        text not null,                    -- the APX1- share code
  name        text not null,
  author_id   uuid not null,
  author      text not null,
  length_m    integer not null,
  style       text,
  bridges     integer not null default 0,
  created_at  timestamptz not null default now(),
  likes       integer not null default 0,
  plays       integer not null default 0,
  hidden      boolean not null default false
);
create index if not exists shared_tracks_new on public.shared_tracks (created_at desc) where not hidden;
create index if not exists shared_tracks_top on public.shared_tracks (likes desc) where not hidden;

create table if not exists public.track_likes (
  track_id   text not null references public.shared_tracks(id) on delete cascade,
  player_id  uuid not null,
  primary key (track_id, player_id)
);

alter table public.shared_tracks enable row level security;
alter table public.track_likes enable row level security;
revoke all on public.shared_tracks from anon, authenticated;
revoke all on public.track_likes from anon, authenticated;

-- Shares a track (or renames it, if you shared it first). Returns true if
-- it's in the gallery.
create or replace function public.share_track(p_id text, p_code text, p_name text, p_me uuid,
                                              p_author text, p_length integer, p_style text, p_bridges integer)
returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if p_id !~ '^my_[0-9a-f]{6,40}$' or p_code !~ '^APX1-[A-Za-z0-9_-]+$'
     or length(p_code) < 17 or length(p_code) > 2000 or p_length < 700 or p_length > 8000 then
    return false;
  end if;
  insert into shared_tracks (id, code, name, author_id, author, length_m, style, bridges)
  values (p_id, p_code, left(coalesce(nullif(trim(p_name), ''), 'Track'), 30), p_me,
          left(coalesce(nullif(trim(p_author), ''), 'Driver'), 20), p_length, left(p_style, 12),
          greatest(least(coalesce(p_bridges, 0), 2), 0))
  on conflict (id) do update set name = excluded.name, code = excluded.code
    where shared_tracks.author_id = p_me;
  return true;
end $$;

-- A page of the gallery: sort 'top' (most liked), 'new', or 'played'.
create or replace function public.list_tracks(p_sort text default 'top', p_me uuid default null,
                                              p_limit integer default 30, p_offset integer default 0)
returns table (id text, code text, name text, author text, length_m integer, style text,
               bridges integer, likes integer, plays integer, created_at timestamptz,
               liked boolean, mine boolean)
language sql stable security definer set search_path = public as $$
  select t.id, t.code, t.name, t.author, t.length_m, t.style, t.bridges, t.likes, t.plays, t.created_at,
         exists (select 1 from track_likes l where l.track_id = t.id and l.player_id = p_me),
         coalesce(t.author_id = p_me, false)
  from shared_tracks t
  where not t.hidden
  order by
    case when p_sort = 'new' then extract(epoch from t.created_at) end desc nulls last,
    case when p_sort = 'played' then t.plays end desc nulls last,
    t.likes desc, t.plays desc, t.created_at desc
  limit least(greatest(p_limit, 1), 50) offset greatest(p_offset, 0)
$$;

-- The track of the week: the most liked of those shared in the last 7 days
-- (or ever, while the gallery's quiet).
create or replace function public.track_of_week(p_me uuid default null)
returns table (id text, code text, name text, author text, length_m integer, style text,
               bridges integer, likes integer, plays integer, created_at timestamptz,
               liked boolean, mine boolean)
language sql stable security definer set search_path = public as $$
  select t.id, t.code, t.name, t.author, t.length_m, t.style, t.bridges, t.likes, t.plays, t.created_at,
         exists (select 1 from track_likes l where l.track_id = t.id and l.player_id = p_me),
         coalesce(t.author_id = p_me, false)
  from shared_tracks t
  where not t.hidden
  order by (t.created_at > now() - interval '7 days') desc, t.likes desc, t.plays desc, t.created_at desc
  limit 1
$$;

-- Like (p_on = true) or unlike. Returns the track's likes now.
create or replace function public.like_track(p_id text, p_me uuid, p_on boolean)
returns integer
language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  if not exists (select 1 from shared_tracks where id = p_id) then
    return 0;
  end if;
  if p_on then
    insert into track_likes (track_id, player_id) values (p_id, p_me) on conflict do nothing;
  else
    delete from track_likes where track_id = p_id and player_id = p_me;
  end if;
  update shared_tracks set likes = (select count(*) from track_likes where track_id = p_id)
    where id = p_id returning likes into n;
  return coalesce(n, 0);
end $$;

-- Someone started a race on it.
create or replace function public.played_track(p_id text)
returns void
language sql security definer set search_path = public as $$
  update shared_tracks set plays = plays + 1 where id = p_id
$$;

grant usage on schema public to anon, authenticated;
revoke all on function public.share_track(text, text, text, uuid, text, integer, text, integer) from public;
revoke all on function public.list_tracks(text, uuid, integer, integer) from public;
revoke all on function public.track_of_week(uuid) from public;
revoke all on function public.like_track(text, uuid, boolean) from public;
revoke all on function public.played_track(text) from public;
grant execute on function public.share_track(text, text, text, uuid, text, integer, text, integer) to anon, authenticated;
grant execute on function public.list_tracks(text, uuid, integer, integer) to anon, authenticated;
grant execute on function public.track_of_week(uuid) to anon, authenticated;
grant execute on function public.like_track(text, uuid, boolean) to anon, authenticated;
grant execute on function public.played_track(text) to anon, authenticated;
