-- The gymnasts ROCORI and Albany share are "ROCORI-Albany", with ROCORI's logo (BP app docs/plans/game-card, ticket 54;
-- Jesse's yes 2027-01-01, mock A). The league and ROCORI's own calendar write the team as Albany, so the page of the
-- Jan 15 meet showed only Albany to a neighbour who follows ROCORI. A team of its own, as the St. Cloud co-ops have:
-- Albany's other sports stay Albany's.
--
--   teams             one new row, rocori-albany: ROCORI's logo file, Albany's colours (the card as it was).
--   team_activities   ROCORI's Gymnastics takes this team's games in place of Albany's.
--   club_events       the nine meets of two schools under it, two of them past, with the words read_events.py now
--                     gives them (SHARED_TEAMS), so the next morning read changes nothing. Nobody is Going to one.
--
-- Roll back: the nine rows' team_ids, title and description with "Albany" again, the activity's coop = 'albany', then
-- delete from public.teams where id = 'rocori-albany'.

insert into public.teams (id, name, short_name, local, logo_url, color, colors)
select 'rocori-albany', 'ROCORI-Albany', 'ROCORI-Albany', false, r.logo_url, a.color, a.colors
from (select 1) one
left join public.teams r on r.id = 'rocori'
left join public.teams a on a.id = 'albany'
on conflict (id) do update
  set name = excluded.name, short_name = excluded.short_name, logo_url = excluded.logo_url, color = excluded.color, colors = excluded.colors;

update public.team_activities set coop = 'rocori-albany'
where team_id = 'rocori' and name = 'Gymnastics - Girls' and coop = 'albany';

update public.club_events e
   set team_ids = array_replace(e.team_ids, 'albany', 'rocori-albany'), title = m.title, description = m.about
  from (values
    ('722e8434-2ed0-4149-9d13-8c393f877acb'::uuid, 'ROCORI Gymnastics vs Morris · JV', 'JV gymnastics: ROCORI-Albany hosts Morris Area-Chokio-Alberta-Hancock.'),
    ('3302059b-bc9c-4acc-b9e1-626031c886ff', 'Benson-KMS Gymnastics vs ROCORI-Albany', 'Varsity gymnastics: Benson-KMS hosts ROCORI-Albany.'),
    ('23747200-ac0a-45d2-a662-ab0aedfe3193', 'Maple Lake Gymnastics vs ROCORI-Albany', 'Varsity gymnastics: Maple Lake hosts ROCORI-Albany.'),
    ('65bf02d1-0bc2-4ccf-95b9-1bb913ee1565', 'ROCORI-Albany Gymnastics vs Little Falls', 'Varsity gymnastics: ROCORI-Albany hosts Little Falls.'),
    ('849b7557-a70e-4d84-a2d0-db8cdf215e2c', 'Annandale Gymnastics vs ROCORI-Albany', 'Varsity gymnastics: Annandale hosts ROCORI-Albany.'),
    ('30b69f54-0db5-4b0a-95ad-b1a630e0d1fc', 'Annandale Gymnastics vs ROCORI · JV', 'JV gymnastics: Annandale hosts ROCORI-Albany.'),
    ('695a0258-a7bd-4fbd-9fc0-a0990ecc0d43', 'New London Gymnastics vs ROCORI · JV', 'JV gymnastics: New London-Spicer hosts ROCORI-Albany.'),
    ('29cc8e12-a099-4930-bf77-34b74edcb2dd', 'Paynesville Gymnastics vs ROCORI · JV', 'JV gymnastics: Paynesville Area-EVW hosts ROCORI-Albany.'),
    ('db244187-bc60-4831-b7eb-271855c13e7e', 'Paynesville Gymnastics vs ROCORI', 'Varsity gymnastics: Paynesville Area-EVW hosts ROCORI-Albany.')
  ) as m (id, title, about)
 where e.id = m.id and 'albany' = any(e.team_ids);
