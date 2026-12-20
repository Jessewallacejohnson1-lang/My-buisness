-- BP app break-it 03: a shared Event decided in Review tells its poster, as a post's does. The trigger fired only for
-- kind = 'post'; now Events too, with their own words and their page's link (the alert opens the Event, which may be
-- more than two weeks out and not on Town yet). Copied from 20261207211804_launch_alerts.sql section 8.
create or replace function private.alert_post_review()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() or new.submitted_by = auth.uid() then
    return null;
  end if;
  if new.kind = 'event' then
    perform private.push(array[new.submitted_by], 'post_review', null,
                         case new.status when 'approved' then 'Your event is live.' else 'Your event wasn''t approved.' end,
                         case new.status when 'approved' then 'https://blockpartymn.com/e/' || new.id end);
  else
    perform private.push(array[new.submitted_by], 'post_review', null,
                         case new.status when 'approved' then 'Your post is live.' else 'Your post wasn''t approved.' end,
                         p_post := new.id);
  end if;
  return null;
exception when others then
  raise warning 'alert_post_review: %', sqlerrm;
  return null;
end;
$$;

drop trigger club_events_review_alert on public.club_events;
create trigger club_events_review_alert after update of status on public.club_events
  for each row when (old.status = 'pending' and new.status in ('approved', 'rejected') and new.kind in ('post', 'event'))
  execute function private.alert_post_review();
