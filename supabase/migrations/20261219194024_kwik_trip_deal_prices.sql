-- Kwik Trip's holiday specials name each deal with its price (Jesse, 2026-12-19, BP app references/news-card-deals).
-- Prices read on kwiktrip.com/savings/daily-deals on 2026-12-19, good Dec 15-28 (car washes to Dec 25).
update public.board_items
   set blurb = '$1.29 muffins, $1.79 corn dogs, pizza from $6.99, 10 car washes for $85'
 where id = '848969f8-7ec4-494a-a6e7-1a6ad056faaa'
   and blurb = 'Muffins, corn dogs, pizza, car wash cards';
