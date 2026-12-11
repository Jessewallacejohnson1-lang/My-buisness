-- Fix, 2026-12-10 morning report. Jesse: "Yes, agree" (2026-12-10).

-- Feeney News: the post names the award Region 6 Offensive Player of the Year; the title dropped "Offensive"
-- (the feed judges split).
update public.board_items set title = 'Feeney: Region 6 Offensive POY'
where id = '946eef8a-ad7f-4c17-9f7b-132e9c6c5583';
