-- An ad that is true on any day stays 30 days, not 7 (Jesse, 2026-12-30: "yes to both"; BP app town-feed 108): a
-- business's News at importance 1 with no last day, as private.town_feed calls one. The rest of private.news_cards is
-- 20261130045411_one_news_card.sql's, word for word; the watch's copy is sources/scripts/write_judged.news_times.
-- Roll back: re-run that file's private.news_cards as create or replace.
create or replace function private.news_cards(p_news uuid[], p_now timestamptz)
returns table (id uuid, title text, blurb text, category text, source_name text, source_url text, place_entry_id text,
               importance smallint, must_know boolean, interests text[], shows_at timestamptz, leaves_at timestamptz,
               image_url text, poster jsonb, place_picture jsonb, heart_count int, hearted boolean, published_at timestamptz)
language sql
stable
security invoker
set search_path = ''
as $$
  select b.id, b.title, b.blurb, b.category, b.source_name, b.source_url, b.place_entry_id, b.importance, b.must_know,
         b.interests, a.shows_at, l.leaves_at, np.url, np.poster, private.entry_picture(b.place_entry_id),
         private.news_heart_count(b.id),
         exists (select 1 from public.news_likes h where h.item_id = b.id and h.user_id = auth.uid()),
         b.published_at
  from public.board_items b
  cross join lateral (
    select case when b.published_at > b.created_at + interval '1 hour' then b.published_at
                else least(b.posted_at, b.published_at) end as shows_at
  ) a
  cross join lateral (
    select case when d.last_day is not null
                then least(a.shows_at + interval '30 days', (d.last_day + 1)::timestamp at time zone 'America/Chicago')
                -- An ad that is true on any day, as private.town_feed calls one.
                when b.importance = 1 and b.category = 'business' and b.starts_at is null and b.team_ids is null
                then a.shows_at + interval '30 days'
                else a.shows_at + interval '7 days' end as leaves_at
    from (select coalesce(b.ends_on,
                          case when (b.starts_at at time zone 'America/Chicago')::date >= (b.published_at at time zone 'America/Chicago')::date
                               then (b.starts_at at time zone 'America/Chicago')::date end) as last_day) d
  ) l
  left join lateral private.news_photo(b.id) np on true
  where b.id = any (p_news)
    and b.status = 'published'
    and b.category in ('business', 'announcement', 'campus', 'school', 'road')
    and nullif(btrim(b.source_url), '') is not null
    and b.published_at <= p_now
    and l.leaves_at > p_now
$$;

-- "Sojourn trains 7 KAP providers" is staff news, not an ad: its last day is the day its week ends, so it still leaves.
update public.board_items set ends_on = '2026-12-30'
where title = 'Sojourn trains 7 KAP providers' and source_name = 'Sojourn Counseling Group' and ends_on is null;
