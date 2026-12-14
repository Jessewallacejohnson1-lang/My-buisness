-- A Group's look (BP app docs/plans/start-a-group, ticket 10; Jesse's yes to this change, 2026-12-11 and 2026-12-12):
-- the Admin picks its card colour (one of six) and one Pinned message, which the Group page's cards show.
--   1. private.group_looks: the two values, one row per Group. Kept out of public.clubs, as private.group_edits is:
--      a column of clubs could be read through REST, and Pinned is for members only.
--   2. set_group_look: the Admin's alone (private.runs_group), as edit_group. Pinned is a message to the members, as a
--      Group chat message is, so it needs no check before it shows; it never shows to anyone outside the Group.
--   3. get_group_look: the colour to anyone who may see the Group (the "read clubs" rule), Pinned to its members and
--      its Admin only.

-- 1.
create table private.group_looks (
  club_id uuid primary key references public.clubs (id) on delete cascade,
  colour text check (colour in ('cream', 'green', 'blue', 'pink', 'lilac', 'sand')),
  pinned text check (char_length(pinned) between 1 and 280)
);
revoke all on private.group_looks from public, anon, authenticated;

-- 2. Both values each save: nil (or blank Pinned) clears it.
create function public.set_group_look(p_club uuid, p_colour text, p_pinned text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v_pinned text := nullif(btrim(coalesce(p_pinned, '')), '');
begin
  if not private.runs_group(p_club, me) then
    raise exception 'only the Admin edits' using errcode = '42501';
  end if;
  if p_colour is not null and p_colour not in ('cream', 'green', 'blue', 'pink', 'lilac', 'sand') then
    raise exception 'a card colour of cream, green, blue, pink, lilac or sand' using errcode = '22023';
  end if;
  if char_length(v_pinned) > 280 then
    raise exception 'a Pinned message of at most 280 letters' using errcode = '22023';
  end if;
  if p_colour is null and v_pinned is null then
    delete from private.group_looks where club_id = p_club;
  else
    insert into private.group_looks (club_id, colour, pinned) values (p_club, p_colour, v_pinned)
    on conflict (club_id) do update set colour = excluded.colour, pinned = excluded.pinned;
  end if;
end;
$$;
revoke execute on function public.set_group_look(uuid, text, text) from public, anon;
grant execute on function public.set_group_look(uuid, text, text) to authenticated;

-- 3. {"colour", "pinned"}, each null when unset or not yours to see; null for a Group you may not see.
create function public.get_group_look(p_club uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
           'colour', l.colour,
           'pinned', case when c.submitted_by = auth.uid()
                            or exists (select 1 from public.club_members m
                                       where m.club_id = c.id and m.user_id = auth.uid())
                          then l.pinned end)
  from public.clubs c
  left join private.group_looks l on l.club_id = c.id
  where c.id = p_club
    and ((c.status = 'approved' and (not c.private or private.inside_group(c.id)))
         or c.submitted_by = auth.uid()
         or (c.status = 'pending' and private.sees_group(c.id)))
$$;
revoke execute on function public.get_group_look(uuid) from public;
grant execute on function public.get_group_look(uuid) to anon, authenticated;
