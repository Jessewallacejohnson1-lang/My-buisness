-- BP app break-it 32: a blocked neighbour's name and photo still showed on their Event cards.
--
-- The Town feed's and the Event calendar's cards come from copies a job builds every 5 minutes with no one signed in
-- (20261209043750_feed_card_copy.sql, 20261208151536_calendar_school_games.sql). In a copy private.findable's block
-- test has no reader, so the neighbour who posted an Event is always its host. Both readers of the copies handed that
-- card to everyone but the poster. Now a reader blocked with the poster (either way; private.blocked_between) gets the
-- card private.event_cards builds for them, as for their own Events: its Place as host, or no host.
--
--   private.feed_cards            the Town feed's cards: such a row leaves `copied`, so `built` builds it.
--   private.town_calendar_for_me  the Event calendar's: such a row joins `own`, answered whole and not `shared`, so
--                                 get_town_calendar_mine sends the card itself and the file's is never shown.
--   private.blocked_between       anon may run it: feed_cards runs as its caller, and Postgres checks the right when
--                                 the query starts, signed out too (where the test is never asked).
--
-- No data changes. Roll back: `create or replace` both from 20261209044451_feed_cards_signed_out.sql and
-- 20261211120102_town_files.sql, and `revoke execute on function private.blocked_between(uuid, uuid) from anon`.
-- Applied live only with Jesse's yes.

grant execute on function private.blocked_between(uuid, uuid) to anon;

-- From 20261209044451_feed_cards_signed_out.sql.
create or replace function private.feed_cards(p_events uuid[])
returns table (id uuid, card jsonb)
language sql
stable
security invoker
set search_path = ''
as $$
  with copied as materialized (
    select c.id, c.card
    from private.feed_card_copied(p_events) c
    where private.feed_card_fresh() and (auth.uid() is null or c.submitted_by is distinct from auth.uid())
      -- A neighbour blocked with the reader: their card is built for the reader below, so it never names them.
      and (auth.uid() is null or c.submitted_by is null or not private.blocked_between(auth.uid(), c.submitted_by))
  ),
  -- The reader's own, and any the copy lacks, built now.
  built as materialized (
    select b.id, b.card
    from private.event_cards(array(select x from unnest(p_events) x except select c.id from copied c)) b
  ),
  -- Going or hearted: these cards take the reader's Going, heart and both counts.
  mine as materialized (
    select r.event_id as id from public.event_rsvps r
    where r.user_id = auth.uid() and r.event_id in (select c.id from copied c)
    union
    select l.event_id from public.event_likes l
    where l.user_id = auth.uid() and l.event_id in (select c.id from copied c)
  ),
  going as materialized (
    select g.event_id, g.n from private.card_going(array(select m.id from mine m)) g
  ),
  friends as materialized (
    select f.event_id, f.people, f.last_at
    from private.friends_going(case when auth.uid() is not null then array(select c.id from copied c) end) f
  )
  select c.id,
         c.card
         || case when m.id is null then '{}'::jsonb else jsonb_build_object(
              'going', exists (select 1 from public.event_rsvps r where r.event_id = c.id and r.user_id = auth.uid()),
              'hearted', exists (select 1 from public.event_likes l where l.event_id = c.id and l.user_id = auth.uid()),
              'going_count', coalesce(g.n, 0),
              'heart_count', private.heart_count(c.id)) end
         || case when f.event_id is null then '{}'::jsonb else jsonb_build_object(
              'friends_going', f.people,
              'friends_going_at', f.last_at) end
  from copied c
  left join mine m on m.id = c.id
  left join going g on g.event_id = c.id
  left join friends f on f.event_id = c.id
  union all
  select b.id, b.card from built b
$$;

-- From 20261211120102_town_files.sql.
create or replace function private.town_calendar_for_me(p_now timestamptz)
returns table (id uuid, card jsonb, mine jsonb, shared boolean)
language sql
stable
security invoker
set search_path = public
as $$
  with copy as materialized (
    select c.id, c.card, c.for_all,
           c.submitted_by is not null and private.blocked_between(auth.uid(), c.submitted_by) as blocked
    from private.town_calendar_copied() c where c.submitted_by is distinct from auth.uid()
  ),
  copied as materialized (
    select c.id, c.card, c.for_all from copy c where not c.blocked
  ),
  -- The reader's own Events, and those of a neighbour blocked with the reader (the copy's card names them), built now.
  own as materialized (
    select o.id from private.town_calendar_events(p_now, auth.uid()) o(id)
    union
    select c.id from copy c where c.blocked
  ),
  asked as (
    select array(select c.id from copied c union all select o.id from own o) as ids
  ),
  shown as materialized (
    select s.id from asked a, private.events_shown_to(a.ids, p_now) s(id)
    except
    select h.id from asked a, private.events_hidden_by(a.ids) h(id)
    except
    select g.id from asked a, private.calendar_games_out(a.ids) g(id)
  ),
  -- Going or hearted: these cards take the reader's Going, heart and both counts.
  mine as materialized (
    select r.event_id as id from public.event_rsvps r where r.user_id = auth.uid()
    union
    select l.event_id from public.event_likes l where l.user_id = auth.uid()
  ),
  going as materialized (
    select g.event_id, g.n from private.card_going(array(select m.id from mine m)) g
  ),
  friends as materialized (
    select f.event_id, f.people, f.last_at from private.friends_going(array(select s.id from shown s)) f
  )
  select c.id,
         c.card,
         case when m.id is null then '{}'::jsonb else jsonb_build_object(
           'going', exists (select 1 from public.event_rsvps r where r.event_id = c.id and r.user_id = auth.uid()),
           'hearted', exists (select 1 from public.event_likes l where l.event_id = c.id and l.user_id = auth.uid()),
           'going_count', coalesce(g.n, 0),
           'heart_count', private.heart_count(c.id)) end
         || case when f.event_id is null then '{}'::jsonb else jsonb_build_object(
           'friends_going', f.people,
           'friends_going_at', f.last_at) end,
         c.for_all
  from copied c
  join shown s on s.id = c.id
  left join mine m on m.id = c.id
  left join going g on g.event_id = c.id
  left join friends f on f.event_id = c.id
  union all
  select ec.id, ec.card, '{}'::jsonb, false
  from private.event_cards(array(select o.id from own o join shown s on s.id = o.id)) ec
$$;
