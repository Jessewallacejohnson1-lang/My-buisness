-- One picture for a Place wherever it shows (BP app business-accounts 15): the one its Town card's mark shows,
-- `private.entry_picture` (its logo, else Search's, else its photo). Switch and New post read Search's logo alone and
-- Following read `public.place_picture` (photo first), so Holistic Flower Farm showed "H" or a photo beside a card
-- that showed its logo.

-- The Place's mark, as its Town card shows it: what Switch and New post show for the Place an Owner runs.
create or replace function public.place_mark(p_entry text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select private.entry_picture(p_entry)
$$;

revoke execute on function public.place_mark(text) from public;
grant execute on function public.place_mark(text) to anon, authenticated;

-- 20261027143913_city_pages.sql's my_follows, a Place's picture now its card's mark (`private.entry_picture`).
create or replace function public.my_follows()
returns table (target_type text, target_id uuid, name text, kind text, picture text, picture_kind text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
begin
  return query
    select x.* from (
      select 'profile'::text, t.target_id, p.display_name, null::text,
             case when p.avatar_url like 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/'
                                         || p.user_id::text || '/%' then p.avatar_url end,
             'photo'::text
      from public.town_follows t
      join public.town_profiles p on p.user_id = t.target_id
      where t.follower_id = me and t.target_type = 'profile' and private.findable(t.target_id)
      union all
      select 'place'::text, t.target_id, pl.name, pl.primary_type, pic ->> 'url', pic ->> 'kind'
      from public.town_follows t
      join public.places pl on pl.id = t.target_id
      cross join lateral (select private.entry_picture(pl.entry_id) as pic) pp
      where t.follower_id = me and t.target_type = 'place'
      union all
      select 'team'::text, t.target_id, tm.short_name, 'team'::text, tm.logo_url, 'logo'::text
      from public.town_follows t
      join public.teams tm on tm.uuid = t.target_id
      where t.follower_id = me and t.target_type = 'team'
      union all
      select 'page'::text, t.target_id, pg.name, pg.kind, pg.picture, pg.picture_kind
      from public.town_follows t
      join public.town_pages pg on pg.id = t.target_id
      where t.follower_id = me and t.target_type = 'page'
      union all
      select 'board'::text, t.target_id, b.name, b.city_name, null::text, null::text
      from public.town_follows t
      join public.city_boards b on b.id = t.target_id
      where t.follower_id = me and t.target_type = 'board'
    ) x (target_type, target_id, name, kind, picture, picture_kind)
    order by lower(x.name), x.target_id;
end;
$$;
