-- An Area news's card says its town (BP app area-news 04; Jesse's yes at Check-in 1, 2026-12-22: "yes to all"). Adds only.
--
--   private.news_photo   the poster the Town feed, Following, Liked and the bell's News read now carries
--                        "town": board_items.town ("Sartell", "Central Minnesota") when the News has one, which only
--                        Area news does (area-news 02); a blank one is left out. The app's News card says it in place
--                        of "News" ("Sartell · 2d"). Copied from 20261219090654_newsroom.sql, its newest version, with
--                        the town line added.
--
-- Roll back: re-run private.news_photo from 20261219090654_newsroom.sql.

create or replace function private.news_photo(p_news uuid)
returns table (url text, poster jsonb)
language sql
stable
security invoker
set search_path = public
as $$
  select q.url,
         nullif(coalesce(q.poster, '{}'::jsonb)
                || case when b.newsroom then '{"newsroom": true}'::jsonb else '{}'::jsonb end
                -- Area news (area-news 04): its town, for the card's line.
                || jsonb_strip_nulls(jsonb_build_object('town', nullif(btrim(b.town), ''))), '{}'::jsonb)
  from public.board_items b
  left join lateral (
    select q.url,
           jsonb_build_object('aspect', q.width::float8 / nullif(q.height, 0))
           || case when q.whole then '{"flyer": true}'::jsonb else '{}'::jsonb end
           || coalesce((select jsonb_build_object('photos', jsonb_agg(r.url order by r.position, r.id))
                          from (select r.url, r.position, r.id
                                  from public.place_photos r
                                 where r.news_id = p_news and r.status = 'live' and r.kind = 'news'
                                 order by r.position, r.id
                                 limit 10) r
                        having count(*) > 1), '{}'::jsonb) as poster
    from public.place_photos q
    where q.news_id = p_news and q.status = 'live' and q.kind = 'news'
    order by q.position, q.id
    limit 1
  ) q on true
  where b.id = p_news;
$$;
revoke execute on function private.news_photo(uuid) from public;
grant execute on function private.news_photo(uuid) to anon, authenticated;
