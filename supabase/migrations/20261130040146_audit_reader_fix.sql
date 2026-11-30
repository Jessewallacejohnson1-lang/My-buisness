-- Data audit 2026-11-29: the readers no longer undo the game fixes (Jesse's yes, 2026-11-29). BP app data-audit 04, 05.
-- Re-read live first: GM-02's team order and titles, GM-05's two JV rows and GM-07's quad are still as
-- 20261129174821 set them; GM-04 is set again here.

-- GM-02: the league reader now takes River Lakes Arena's games from ROCORI's page (River Lakes hosts). The four
-- upcoming rows move to that source, so its next read updates them instead of adding a second copy beside Albany's
-- (club_events is keyed by source and id). The two Abouts nobody re-reads say it as the reader now does.
update public.club_events set source_name = 'ROCORI High School', source_url = 'https://www.mshsl.org/group/491/full-schedule'
where id in ('6d90cd61-5c9e-47c1-b844-9f05e5b42609','29a9830b-2920-402c-825d-7f7622095c59',
             'd51d7fd0-43df-4255-8ba4-532dc2ca7e9a','bdfe6ed1-7d77-4a64-b0d9-3c1e662690bd')
  and source_name = 'Albany High School';
update public.club_events set description = 'Varsity girls hockey: River Lakes hosts Sartell-Sauk Rapids.'
where id = '6d90cd61-5c9e-47c1-b844-9f05e5b42609' and description = 'Varsity girls hockey: Sartell-Sauk Rapids and River Lakes play.';
update public.club_events set description = 'Varsity girls hockey: River Lakes hosts Cloquet-Esko-Carlton.'
where id = '29a9830b-2920-402c-825d-7f7622095c59' and description = 'Varsity girls hockey: Cloquet-Esko-Carlton and River Lakes play.';

-- GM-04:the 7:30 PM social read on Nov 29 re-read SJU's Facebook post and wrote it back to a plain Event (the writer
-- read no game off a post from "SJU Athletic Activities"). As the fixed writer now reads it: its title as posted,
-- the round as its occasion, as the Athletics calendar writes "SJU Hockey vs UW-Superior: Senior Night".
update public.club_events set sport = 'Football', team_ids = array['saint-johns', 'depauw'], occasion = 'NCAA Third Round'
where id = 'c5664415-4d45-40e9-82b1-58b3325a6567' and team_ids is null;

-- PH-07: Grand Forks Central's colour from its round GF mark (maroon), in place of #767676 read from the old banner.
update public.teams set color = '#522E33', colors = array['#522E33'] || colors[2:]
where id = 'grand-forks-central' and color = '#767676';
