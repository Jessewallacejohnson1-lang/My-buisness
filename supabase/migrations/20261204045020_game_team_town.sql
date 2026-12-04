-- A town or junior team opened from a game card opens with no activities skeleton (BP app school-search 13; Jesse,
-- 2026-12-03: "yes i agree"): each team in a game says its `town` (teams.town, school-search 12), so the app knows it
-- plays one sport before its page's read lands, as it does from Search. A school's is null.

-- 20261202220733_game_action_photos.sql's event_game, with each team's town.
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
                                                  'colors', t.colors, 'nickname', t.nickname,
                                                  'town', t.town) order by k.n)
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
