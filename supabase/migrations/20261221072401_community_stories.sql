-- Community stories (BP app friends 23): the good or new things in the Town, for the Friends tab's Community tab. A
-- story is a News with a mark (news_id) or, from friends 24, a neighbour's post (post_id), never both. Everyone reads
-- them; only the server writes them: the community-stories agent (friends 25) adds rows with
-- `insert ... on conflict do nothing`. Jesse's yes, 2026-12-20: "a new list of Community stories in the live database,
-- adds only".
create table if not exists public.community_stories (
  id        bigint generated always as identity primary key,
  news_id   uuid unique references public.board_items (id) on delete cascade,
  post_id   uuid unique references public.club_events (id) on delete cascade,
  picked_on date not null default current_date,
  why       text,
  check (num_nonnulls(news_id, post_id) = 1)
);

alter table public.community_stories enable row level security;
drop policy if exists "read community stories" on public.community_stories;
create policy "read community stories" on public.community_stories for select to anon, authenticated using (true);
grant select on public.community_stories to anon, authenticated;

-- The first fill (2026-12-20): the 27 News of the last 90 days both agent checks kept, college sports only for big
-- moments, one per double (BP app docs/plans/friends/assets/23-first-fill.json, "live": true). Jesse: "yes to all".
insert into public.community_stories (news_id, why) values
  ('a52e5bd5-9fbc-4f8a-b4f1-6655589ac580', 'SJU QB named AP national Player of the Year'),
  ('14d4fe22-2b68-429a-a11e-e021e91116e3', 'New instructors at KPower Yoga St. Joseph'),
  ('d0a678a3-6ed7-4df9-9030-d54d300b3ff9', 'Prep sixth graders raised $450 for Toys for Tots'),
  ('d9c79fee-5ac2-4744-9eb0-c7957a259d87', 'Former CSB champion qualifies for Olympic Trials'),
  ('41ccd89f-11d0-4548-968e-6324a893cc6a', 'SJU wrestler wins MSOE title'),
  ('17de70aa-1718-4b10-be24-56bdab02045f', 'CSB swimmer breaks school record'),
  ('7594df62-14ad-4f0e-a641-fe20b79fb2e9', 'Market food drive for Community Food Shelf'),
  ('857e2ea8-f686-48b3-a2df-55000ce7d63e', 'CSB relay sets school record'),
  ('bc2f5d0a-2cde-456f-8de4-2b11a011bc82', 'CSB swimmer sets 200 free record'),
  ('a308417f-b883-4f6e-a440-53f3aea0ed01', 'SJU advances to NCAA quarterfinals'),
  ('c0fa3e3e-6ec9-4247-b34d-a3eef0801f99', 'Feeney named Gagliardi Trophy semifinalist'),
  ('0819eca5-29ad-4d8d-ab65-dfed3262898f', 'Coat drive for St. Joseph Food Shelf'),
  ('46b2f1cb-e3b2-462d-8b76-af9c6293740c', 'SJU wins NCAA playoff game, advances'),
  ('4b8c0db2-1399-4ccf-81b2-7c85cede2dd7', 'SJU kicker national award semifinalist'),
  ('3101152d-1c95-4c78-8968-075d0d6f4644', 'Prep athlete named state Athlete of the Year'),
  ('82713b84-f442-4e94-bc51-41317313b8b8', 'Bennie two-time All-American'),
  ('afc64e72-0dfd-46cd-8a87-7d69d115b8fb', 'Prep food drive raises $3,274 and food'),
  ('78b79d35-d0cc-4519-bde4-c560c8905798', 'St. Joseph printmaker wins McKnight honor'),
  ('0066215f-8358-4b2e-a8a5-ea2cca0c3b23', 'Grey Face gives free pet food'),
  ('15c92871-a6eb-4fa4-973c-aaa3a7456b1a', 'SJU giving day donation drive'),
  ('c9bcaef9-e6df-4bec-814c-382b2604feb9', 'Johnnies to NCAA playoffs, runner to nationals'),
  ('f9cb167e-61eb-461b-8685-8b77c370a31a', 'CSB wins MIAC quarterfinal, milestone'),
  ('f69d8d15-9e52-42e9-981a-f28b53c5e0f4', 'New mural finished at Flour & Flower'),
  ('345f1c50-f347-4593-a47f-b9de04241c99', 'SJU student wins top Bahamas scholarship'),
  ('614fdbca-8efc-460f-ac3c-8caf420fdbbb', 'Prep girls win Section 5A title'),
  ('6a1b54b3-596e-4460-9c5b-8e55d6e419ef', 'KPower voted Best Fitness Center fourth year'),
  ('cd9dabfc-86d5-4ab2-9f01-23f473584842', 'New provider joins Well & Company')
on conflict do nothing;

-- The Community tab's read: each story's News card as the Town feed draws it (private.news_cards and its comments
-- count, as get_town_feed adds it), newest News first, from the last 90 days. A story outlives its Town feed days, so
-- its card is asked for as of the moment it was published, when news_cards still kept it, and leaves 90 days on.
-- Not from a place you muted, nor a story you said Not interested to, nor 18+ for someone under 18
-- (get_following_news' rules).
create or replace function public.get_community_stories(p_now timestamptz default now())
returns table (news jsonb)
language sql
stable
security invoker
set search_path = public
as $$
  with me as (
    select p.birthday is null or p.birthday <= (p_now at time zone 'America/Chicago')::date - interval '18 years' as adult
    from (select 1) one
    left join public.town_profiles p on p.user_id = auth.uid()
  )
  select jsonb_build_object(
           'id', n.id, 'title', n.title, 'image_url', n.image_url, 'source_name', n.source_name,
           'created_at', n.shows_at, 'leaves_at', n.published_at + interval '90 days',
           'place_picture', n.place_picture, 'description', n.blurb,
           'kind', 'news'::text, 'source_url', n.source_url,
           'poster', nullif(coalesce(n.poster, '{}'::jsonb)
                            || jsonb_strip_nulls(jsonb_build_object('comments', nullif(private.comment_count(n.id), 0))),
                            '{}'::jsonb),
           'heart_count', n.heart_count, 'hearted', n.hearted)
  from public.community_stories s
  join public.board_items b on b.id = s.news_id
  cross join lateral private.news_cards(array[b.id], b.published_at) n
  cross join me
  where b.published_at > p_now - interval '90 days'
    and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid() and m.host = n.source_name)
    and not exists (select 1 from public.news_hides h where h.user_id = auth.uid() and h.item_id = n.id)
    and (me.adult or not private.adults_only(n.place_entry_id, null, n.title || ' ' || coalesce(n.blurb, '')))
  order by n.published_at desc, n.id
$$;
revoke execute on function public.get_community_stories(timestamptz) from public;
grant execute on function public.get_community_stories(timestamptz) to anon, authenticated;
