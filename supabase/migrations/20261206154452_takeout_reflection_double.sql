-- Data-audit 11: "Reflection: Selected Works" (5347702d, CSB SJU Campus Events) doubles "Emily Sheehan Drawings
-- Exhibition" (908a7e4e-bea0-4cf2-9a52-baf13a402e0f, kept): the same Emily Sheehan show at the Gorecki Gallery,
-- Oct 28 to Dec 14. The copy kept ends on the show's last day; the copy taken out ended a day late (Dec 15).
-- The fuller About (show dates, reception, gallery hours) moves onto the copy kept.
update public.club_events
set description = (select description from public.club_events where id = '5347702d-4985-41a9-94cd-f8d53ea9d97a')
where id = '908a7e4e-bea0-4cf2-9a52-baf13a402e0f';

update public.club_events set status = 'rejected', review_reason = 'other'
where id = '5347702d-4985-41a9-94cd-f8d53ea9d97a';
