-- BP app break-it 55: a post turned down in Review sends its alert with thread `post-rejected`, which send-push hands the
-- phone as Apple's aps.thread-id, so a tap opens the bell (its row "Your post didn't go up.") and not Town. The words,
-- kind, post id and who gets it stay; a live post's alert and both Event alerts stay as they were. Copied from
-- 20261219204540_event_review_alert.sql; the trigger stays as it is.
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
                         p_post := new.id,
                         p_thread := case when new.status = 'rejected' then 'post-rejected' end);
  end if;
  return null;
exception when others then
  raise warning 'alert_post_review: %', sqlerrm;
  return null;
end;
$$;
