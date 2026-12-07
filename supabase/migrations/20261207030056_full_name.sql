-- BP app launch-ready 25: onboarding asks "What's your name?" with a First name and a Last name box, then "What Mom
-- calls you", the name shown (display_name). Nobody sees the first and last name, but Search finds people by them
-- (Jesse, 2026-12-06: "yes" to the plan).
--
-- town_profiles.first_name and last_name: read only by their own account and the read-only ops role, as the rest of
-- the row (schema.sql's own-row and bizops_ro_read policies), as the birthday is. They reach no other person:
-- search_neighbors matches on them and returns only the name shown (private.neighbor_row).
--
-- search_neighbors is 20261013170000_unfriend_and_block.sql line for line (the live one, read 2026-12-06) but for
-- `named`, which folds the full name too, and `matched`, which tries both. Its columns don't change, so it is
-- replaced in place.

alter table public.town_profiles
  add column if not exists first_name text check (char_length(first_name) <= 80),
  add column if not exists last_name text check (char_length(last_name) <= 80);

create or replace function public.search_neighbors(p_words text)
returns table (user_id uuid, display_name text, avatar_url text, since timestamptz,
               relation text, mutual_friends int, friends_since timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  -- The iPhone keyboard types a curly apostrophe: O’Brien finds O'Brien.
  words text := translate(lower(btrim(coalesce(p_words, ''))), '’', '''');
begin
  if words = '' then
    return;
  end if;
  return query
    -- The name first, then who may be found among those it matched: the check runs on a
    -- handful of names, not on every profile in the Town. The name shown, or the first and
    -- last name nobody sees (launch-ready 25).
    with named as (
      select p.user_id, translate(lower(btrim(p.display_name)), '’', '''') as folded,
             translate(lower(btrim(concat_ws(' ', p.first_name, p.last_name))), '’', '''') as full_name
      from public.town_profiles p
      where p.display_name is not null
    ), matched as materialized (
      select n.user_id, n.folded
      from named n
      where starts_with(n.folded, words)
         or exists (select 1 from regexp_split_to_table(n.folded, '\s+') w where starts_with(w, words))
         or (n.full_name <> '' and (starts_with(n.full_name, words)
             or exists (select 1 from regexp_split_to_table(n.full_name, '\s+') w where starts_with(w, words))))
    ), hits as (
      select m.user_id, m.folded
      from matched m
      where private.findable(m.user_id)
      order by starts_with(m.folded, words) desc, m.folded, m.user_id
      limit 20
    )
    select r.*
    from hits h
    cross join lateral private.neighbor_row(me, h.user_id) r
    order by starts_with(h.folded, words) desc, h.folded, h.user_id;
end;
$$;
