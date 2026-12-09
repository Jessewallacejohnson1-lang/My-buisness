-- notifications 04's review (BP app docs/plans/notifications/issues/04-next-alerts.md): a Group Event taken out and put
-- back alerted its members a second time, and a member added by SQL or a script (no one signed in) got "accepted your
-- request". The Group Event now goes once per person (private.push_sent), and the yes needs a signed-in Admin.

create or replace function private.alert_group_event()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- An update alerts only for an Event going live: a trigger's WHEN can't read old on an insert.
  if (tg_op = 'UPDATE' and old.status = 'approved') or new.cancelled_at is not null
     or new.event_date < (now() at time zone 'America/Chicago')::date then
    return null;
  end if;
  perform private.push(private.once(array(select m.user_id from public.club_members m
                                          where m.club_id = new.club_id and m.user_id is distinct from new.submitted_by
                                            and not private.blocked_between(m.user_id, new.submitted_by)),
                                    'group_event', new.id),
                       'group_event', null,
                       (select g.name from public.clubs g where g.id = new.club_id) || ' added an event: '
                         || new.title || ', ' || private.when_words(new.event_date, new.start_time) || '.',
                       'https://blockpartymn.com/e/' || new.id);
  return null;
exception when others then
  raise warning 'alert_group_event: %', sqlerrm;
  return null;
end;
$$;

create or replace function private.alert_group_yes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- answer_join's yes deletes the ask and puts the person in: an Admin adding someone to a private Group. Anyone
  -- joining on their own (an invite, a public Group) is the one writing the row.
  -- A row written by SQL or a script (no one signed in) is nobody's yes.
  if auth.uid() is null or new.user_id = auth.uid() or not exists (select 1 from public.clubs g where g.id = new.club_id and g.private) then
    return null;
  end if;
  perform private.push(array[new.user_id], 'group_yes', null,
                       (select g.name from public.clubs g where g.id = new.club_id) || ' accepted your request.',
                       'https://blockpartymn.com/g/' || new.club_id);
  return null;
exception when others then
  raise warning 'alert_group_yes: %', sqlerrm;
  return null;
end;
$$;
