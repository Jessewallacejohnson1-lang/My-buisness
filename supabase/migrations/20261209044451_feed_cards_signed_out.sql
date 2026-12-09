-- Signed out, the Town feed's cards come from the copy too (BP app town-feed 85). `submitted_by is distinct from
-- auth.uid()` is false for a found Event (no poster) when no one is signed in, so a signed-out read built every card
-- again: right cards, no time saved (185 ms of a 0.4 s read, measured live after 20261209043750).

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
revoke execute on function private.feed_cards(uuid[]) from public;
