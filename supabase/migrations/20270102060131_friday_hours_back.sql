-- Friday hours for 17 Places (BP app docs/plans/data-audit-2027-01, PL-01; Jesse's yes, 2027-01-01: "from tomorrow").
-- The monthly hours read on Jan 1 saved New Year's Day as every Friday. Each row changes only while it still holds
-- what that read wrote.

update public.places set hours = jsonb_set(hours, '{fri}', '[["07:30", "17:00"]]'::jsonb) where id = 'c9038816-1498-4bf2-8724-d726040b608c' and hours -> 'fri' = '[]'::jsonb;  -- St. Joseph Veterinary Clinic
update public.places set hours = jsonb_set(hours, '{fri}', '[["06:00", "18:00"]]'::jsonb) where id = '8d32d5e6-2c7b-47d4-8b58-86afc63e6442' and hours -> 'fri' = '[]'::jsonb;  -- St Joseph Meat Market Inc
update public.places set hours = jsonb_set(hours, '{fri}', '[["09:00", "19:00"]]'::jsonb) where id = '7566738c-0349-4b9e-837b-f0c5ad5ed64e' and hours -> 'fri' = '[]'::jsonb;  -- Minnesota Street Market, Food & Art Co-op
update public.places set hours = jsonb_set(hours, '{fri}', '[["07:30", "17:30"]]'::jsonb) where id = '10d6b505-b952-4b17-a1ba-64b7affe7338' and hours -> 'fri' = '[]'::jsonb;  -- TireMaxx Service Centers
update public.places set hours = jsonb_set(hours, '{fri}', '[["08:30", "18:00"]]'::jsonb) where id = '72d65be0-3f00-4d11-96d5-66259ca589fc' and hours -> 'fri' = '[]'::jsonb;  -- Precision Motorsports
update public.places set hours = jsonb_set(hours, '{fri}', '[["07:30", "12:00"]]'::jsonb) where id = 'c29f89a1-5caa-423a-9424-b08373328871' and hours -> 'fri' = '[]'::jsonb;  -- Chiropractic Connection, PC
update public.places set hours = jsonb_set(hours, '{fri}', '[["12:00", "16:00"]]'::jsonb) where id = '21e97746-5906-433f-8322-76fdb267b86a' and hours -> 'fri' = '[]'::jsonb;  -- Golden Hour Wellness
update public.places set hours = jsonb_set(hours, '{fri}', '[["08:00", "17:00"]]'::jsonb) where id = '2a03a900-5f1a-48b3-89c9-cf90e9ec522d' and hours -> 'fri' = '[]'::jsonb;  -- BDH Service & Performance Inc.
update public.places set hours = jsonb_set(hours, '{fri}', '[["08:00", "17:00"]]'::jsonb) where id = 'cad04bf2-1891-4574-8932-444f25ad00bb' and hours -> 'fri' = '[]'::jsonb;  -- Cole Papers
update public.places set hours = jsonb_set(hours, '{fri}', '[["08:00", "16:30"]]'::jsonb) where id = 'f97e06d6-8cf9-4a75-9acd-b891ba516509' and hours -> 'fri' = '[]'::jsonb;  -- Thomsen's Garden Center
update public.places set hours = jsonb_set(hours, '{fri}', '[["11:00", "14:00"], ["17:00", "22:00"]]'::jsonb) where id = '02280501-5d7d-4c2b-8a6b-2ec671ce9c7c' and hours -> 'fri' = '[]'::jsonb;  -- Krewe Restaurant
update public.places set hours = jsonb_set(hours, '{fri}', '[["09:00", "16:00"]]'::jsonb) where id = '552e72f8-1010-42a2-af3d-78ac06e06b39' and hours -> 'fri' = '[]'::jsonb;  -- Deters Accounting and Tax Service
update public.places set hours = jsonb_set(hours, '{fri}', '[["09:00", "17:00"]]'::jsonb) where id = '805fce4e-79c4-428b-bbb2-ec2799fcaf82' and hours -> 'fri' = '[]'::jsonb;  -- Magnifi Financial
update public.places set hours = jsonb_set(hours, '{fri}', '[["08:30", "12:00"]]'::jsonb) where id = '012f809a-029a-426e-8440-4f55ed50d41e' and hours -> 'fri' = '[]'::jsonb;  -- Exponential Chiropractic Healing Center
update public.places set hours = jsonb_set(hours, '{fri}', '[["14:00", "22:00"]]'::jsonb) where id = '3f3c5259-67f9-491e-9af5-5c4b21a80b58' and hours -> 'fri' = '[["12:00", "22:00"]]'::jsonb;  -- Bad Habit Brewing Company
update public.places set hours = jsonb_set(hours, '{fri}', '[["09:00", "18:00"]]'::jsonb) where id = '132e001b-e5b6-45fa-8db8-18ec28eb0c85' and hours -> 'fri' = '[["09:00", "14:00"]]'::jsonb;  -- W|R Home Co.
update public.places set hours = jsonb_set(hours, '{fri}', '[["08:00", "18:00"]]'::jsonb) where id = '75555b41-25ba-4010-acd8-d8e6089cf09d' and hours -> 'fri' = '[["09:00", "17:00"]]'::jsonb;  -- Bee Line Auto & Sport
