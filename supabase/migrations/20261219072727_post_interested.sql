-- Interested on a post's ••• (BP app docs/plans/backlog/issues/80-post-menu-glass.md; Jesse's yes by name, 2026-12-18:
-- "an Interested signal the server keeps beside Not interested", adds only). One more feed action, written and taken
-- back through set_interested as Not interested is through set_not_interested. Nothing reads it yet: every reader of
-- feed_actions names its own actions, so the Town feed is as it was.
--
-- Roll back: the app first, then the action check of 20261122205750_feed_taps.sql and drop function
-- public.set_interested(uuid, boolean).

alter table public.feed_actions drop constraint feed_actions_action_check;
alter table public.feed_actions add constraint feed_actions_action_check
  check (action in ('view', 'open', 'not_interested', 'reported', 'share', 'photo', 'place', 'map', 'link', 'interested'));

create or replace function public.set_interested(p_item uuid, p_on boolean default true)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  -- One row per person and item, the latest: the once-a-day trigger would skip a second one the same day.
  delete from public.feed_actions where user_id = auth.uid() and item_id = p_item and action = 'interested';
  if p_on then
    insert into public.feed_actions (user_id, item_id, action) values (auth.uid(), p_item, 'interested');
  end if;
end
$$;

revoke execute on function public.set_interested(uuid, boolean) from public, anon;
grant execute on function public.set_interested(uuid, boolean) to authenticated;
