-- Take-out, 2026-12-06 morning report. Jesse's standing yes (2026-10-29, 2026-11-03): doubles, junk and
-- misleading items come out without asking; he is told after.

-- The fuller About moves onto the copy kept before its double goes out.
update public.club_events
set description = (select description from public.club_events where id = 'b4fcc5f5-73be-42af-ac69-5f6479a83cdb')
where id = '7447b820-147d-4c1d-b48b-4575c82972f6';

-- Two copies of one thing.
update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  '4252e289-f790-4995-b394-f5d9e84b8bc5', -- SMS Choir Concerts, Dec 3 (Bound). Kept 4c93f4bc Sartell Middle School Choir Concerts (times by grade).
  '3d7050fa-fc37-43dc-935c-70e8f0b80933', -- JoeTown WinterWalk Festival, Dec 4. Kept 0a8d958b Art and Heritage Place Special Hours (fuller About).
  '085b54e2-cadc-464c-a2e2-7d9cca54367b', -- WinterWalk at Art and Heritage Place, Dec 5. Kept b9e55833 Art & Heritage Place Special Hours.
  '8fba1990-12bf-4413-9023-62b8789e4ebb', -- SJU Wrestling at MSOE Invitational, Dec 5 (Facebook post). Kept 165a38a3 (gojohnnies.com).
  'b4fcc5f5-73be-42af-ac69-5f6479a83cdb', -- Christmas with Saint Ben's and Saint Joh (cut-off title), Dec 5. Kept 7447b820; its About moves over above.
  'e6251215-d924-40ff-b212-d6007ef26139', -- Tech Band Concert, Dec 7, from the district's post with Kennedy as the place. Kept 33821521 (Tech's own calendar).
  'cac8e354-2159-462d-881c-827694573816', -- Cathedral Boys Hockey Tournament, Dec 31 9 AM, followers only, no About. Kept 446af597 Granite City Showcase: Boys Hockey.
  'f28ec3ec-411a-485f-bb26-b221b5c669ea'  -- Lenten Sacred Pause • In-Person, Feb 11, no place. Kept 5e8fb2c9 (the monastery's own, same page).
);

-- Repeat News: the Facebook recap of two Instagram posts still in the feed
-- (857e2ea8 CSB 200 free relay record, 17de70aa Zelen breaks own 100 free mark).
update public.board_items set status = 'archived'
  where id = '7864a5b6-f369-4ede-808d-a616549faeca'; -- CSB swim sets school records
