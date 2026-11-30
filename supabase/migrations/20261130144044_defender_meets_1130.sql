-- The Nov 30 morning called off the Dec 4 Defender meets' copies under Apollo and Tech, though Bound still lists them
-- (BP app data-audit 05; the writer fix in this branch stops it). The girls' meet had no other card, so it is back on;
-- the open and JV meets show through Sartell's copies (0a2408fd, 25190174), so their two doubles are taken out.

update public.club_events set cancelled_at = null
  where id = '41eb8143-eb77-47a5-9f7e-9ac7a41a9522'; -- Defender Wrestling Open · Girls (Apollo)

update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  'bc479bb6-810e-4e8f-b414-9fbbacedbf91', -- Defender Wrestling Open (Apollo); kept 0a2408fd (Sartell)
  'd27f8fdb-1e11-4bc8-881d-ebd8d31be29d'  -- Defender Wrestling Invite · JV (Tech); kept 25190174 (Sartell)
);
