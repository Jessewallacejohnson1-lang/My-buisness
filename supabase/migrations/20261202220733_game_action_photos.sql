-- A game's action photo (BP app game-card 41; Jesse, 2026-11-30: "always get a real photo of a live action shot of the
-- team playing", then A from the mock: the photo fills the game card and tops its page). One photo per team and sport,
-- shown on every game that team plays in it: a place_photos row of kind 'action', its entry_id the team's id behind
-- 'team-' (no place's entry starts so), its subjects the sport and the gender as event_subject and event_gender name
-- them (`{basketball,boys}`), its credit the source's name ("Saint John's Athletics"). sources/scripts/game_photos.py
-- puts one live only when two helpers both say it shows that team playing; a newer one retires the old. A take-down is
-- status 'retired', as for any place photo, and the same file is never saved again (place_photos.save_picture).
-- Search, the map, event_picture and entry_picture read their kinds by name, so an action row shows nowhere else.

alter table public.place_photos drop constraint place_photos_kind_check;
alter table public.place_photos add constraint place_photos_kind_check
  check (kind in ('photo', 'logo', 'scene', 'event', 'flyer', 'news', 'action'));
alter table public.place_photos add constraint place_photos_action_team
  check (kind <> 'action' or (entry_id like 'team-%' and cardinality(subjects) > 0));
-- In no slot of a place: one live per team and sport instead.
drop index public.place_photos_one_per_slot;
create unique index place_photos_one_per_slot on public.place_photos (entry_id, status, position)
  where status <> 'retired' and kind not in ('event', 'flyer', 'news', 'action');
create unique index if not exists place_photos_one_action on public.place_photos (entry_id, subjects)
  where status = 'live' and kind = 'action';

-- 20261023130000_team_nicknames.sql's event_game, with the photo of our team: the one team around St. Joseph
-- (teams.local), else the host, as a game page's Attend picks its colour. Gender from the sport's words, else the
-- school (Saint John's plays men's sports, Saint Ben's women's). No photo: no 'photo' key (an older story's game stays
-- the same), and the card stays split.
create or replace function private.event_game(p_sport text, p_team_ids text[], p_occasion text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when cardinality(p_team_ids) = 2 and p_sport is not null then jsonb_build_object(
    'sport', p_sport,
    'occasion', p_occasion,
    'teams', (select jsonb_agg(jsonb_build_object('name', coalesce(t.name, k.id),
                                                  'short', coalesce(t.short_name, t.name, k.id),
                                                  'logo', t.logo_url, 'color', t.color,
                                                  'id', t.uuid, 'local', coalesce(t.local, false),
                                                  'colors', t.colors, 'nickname', t.nickname) order by k.n)
              from unnest(p_team_ids) with ordinality as k(id, n)
              left join public.teams t on t.id = k.id))
  || coalesce((select jsonb_build_object('photo', jsonb_build_object('url', p.url, 'credit', p.credit, 'site', p.source_url))
              from (select case when count(*) filter (where t.local) = 1
                                then (array_agg(k.id) filter (where t.local))[1] else p_team_ids[1] end as id
                    from unnest(p_team_ids) as k(id) left join public.teams t on t.id = k.id) ours
              join public.place_photos p
                on p.kind = 'action' and p.status = 'live' and p.entry_id = 'team-' || ours.id
               and p.subjects = array_remove(array[
                     private.event_subject(null, p_sport, null),
                     coalesce(private.event_gender(null, p_sport),
                              case ours.id when 'saint-johns' then 'boys' when 'saint-benedict' then 'girls' end)], null)
              order by p.added_at desc
              limit 1), '{}')
  end
$$;
