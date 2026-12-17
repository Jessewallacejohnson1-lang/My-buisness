-- Morning report 2026-12-16, event-photos: Santa's Elf Squad (Clemens Library) is students writing Santa letters,
-- filed as families_kids, so it drew the library's storytime-circle scene (verdicts.json row 322: wrong for this
-- title). Retag it as volunteering; its card falls back to Clemens Library's own picture. Was category 'families_kids'.
update public.club_events set category = 'volunteering'
where id in ('d895d02a-90d9-4a39-8e63-dbc7376f7605', 'fb25b9b8-cb16-43ac-9051-0f5006132f17');
