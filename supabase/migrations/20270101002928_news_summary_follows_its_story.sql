-- A corrected News drops its old summary (BP app docs/plans/news, ticket 07), so its page never says the day the card no
-- longer does. The news desk, the morning writer, the feed judge and a morning's own fixes all write title, blurb or
-- source_url, so the rule sits here and not in each. Another wording keeps the summary: it goes only when a number, a
-- weekday or a month in the card's words changed, or the story's link did. The page then shows the card's own line, and
-- the next morning's job writes a new summary while the story is in its look back (sources/scripts/story_summaries.py).

create function private.news_summary_row() returns trigger
language plpgsql
set search_path = ''
as $$
declare
  days constant text := '\d+|\m(?:mon|tue|wed|thu|fri|sat|sun|jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)';
begin
  if new.summary is distinct from old.summary then return new; end if;
  if new.source_url is distinct from old.source_url
     or array(select distinct m[1] from regexp_matches(lower(concat_ws(' ', new.title, new.blurb)), days, 'g') m order by 1)
        is distinct from
        array(select distinct m[1] from regexp_matches(lower(concat_ws(' ', old.title, old.blurb)), days, 'g') m order by 1)
  then
    new.summary := null;
  end if;
  return new;
end
$$;

create trigger news_summary before update of title, blurb, source_url on public.board_items
  for each row when (old.summary is not null) execute function private.news_summary_row();
