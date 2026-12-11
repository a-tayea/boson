-- Demo catalog only. Schema stays in migrations.
-- now() is the transaction timestamp, so every row would share one created_at
-- and newest-first order would fall through to id. Timestamps are explicit.
-- One variant has both axes null. A second (null, null) row on that product
-- collides with UNIQUE NULLS NOT DISTINCT.
-- image_paths and thumbnail_path are object keys relative to buckets/product-images.
-- Sizes of one color repeat the same paths. The first path is the hero.

BEGIN;

INSERT INTO public.categories (id, name, slug, created_at)
VALUES
  (
    'a1000000-0000-4000-8000-000000000001',
    'Phones',
    'phones',
    timestamptz '2026-01-01 00:00:00+00'
  ),
  (
    'a1000000-0000-4000-8000-000000000002',
    'Tablets',
    'tablets',
    timestamptz '2026-01-01 00:00:01+00'
  ),
  (
    'a1000000-0000-4000-8000-000000000003',
    'Appliances',
    'appliances',
    timestamptz '2026-01-01 00:00:02+00'
  );

INSERT INTO public.products (
  id,
  category_id,
  name,
  description,
  specs,
  rating_avg,
  rating_count,
  created_at
)
VALUES
  (
    'a2000000-0000-4000-8000-000000000001',
    'a1000000-0000-4000-8000-000000000001',
    'Galaxy S24 Ultra 5G',
    'Titanium flagship phone with a large display and all-day battery.',
    $json${"Display": "6.8\" QHD+ AMOLED 120Hz", "Processor": "Snapdragon 8 Gen 3", "Battery": "5,000 mAh · 45W"}$json$::jsonb,
    4.8,
    128,
    timestamptz '2026-06-17 17:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000002',
    'a1000000-0000-4000-8000-000000000001',
    'iPhone 15 Pro',
    'Pro phone in titanium finishes, with storage options for photos and video.',
    $json${"Display": "6.1\" OLED 120Hz", "Processor": "A17 Pro", "Battery": "3,274 mAh"}$json$::jsonb,
    4.9,
    96,
    timestamptz '2026-06-17 16:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000003',
    'a1000000-0000-4000-8000-000000000001',
    'Galaxy A55 5G',
    'Mid-range 5G phone with a bright display and a long update promise.',
    $json${"Display": "6.6\" Super AMOLED 120Hz", "Processor": "Exynos 1480", "Battery": "5,000 mAh"}$json$::jsonb,
    4.4,
    54,
    timestamptz '2026-06-17 12:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000004',
    'a1000000-0000-4000-8000-000000000001',
    'Redmi Note 13',
    'Everyday phone with a large battery and a sharp display.',
    $json${"Display": "6.67\" AMOLED 120Hz", "Processor": "Snapdragon 685", "Battery": "5,000 mAh"}$json$::jsonb,
    4.2,
    41,
    timestamptz '2026-06-17 09:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000005',
    'a1000000-0000-4000-8000-000000000001',
    'Nothing Phone (2)',
    'Transparent-back phone with a bright display and fast charging.',
    $json${"Display": "6.7\" OLED 120Hz", "Processor": "Snapdragon 8+ Gen 1", "Battery": "4,700 mAh"}$json$::jsonb,
    4.3,
    33,
    timestamptz '2026-06-17 10:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000006',
    'a1000000-0000-4000-8000-000000000001',
    'Oppo Reno 11',
    'Slim 5G phone aimed at portraits and all-day use.',
    $json${"Display": "6.7\" AMOLED 120Hz", "Processor": "Dimensity 7050", "Battery": "5,000 mAh"}$json$::jsonb,
    NULL,
    0,
    timestamptz '2026-06-17 08:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000007',
    'a1000000-0000-4000-8000-000000000001',
    'Realme C67',
    'Budget phone with a large display and a charger in the box.',
    $json${"Display": "6.72\" LCD 90Hz", "Processor": "Snapdragon 685", "Battery": "5,000 mAh"}$json$::jsonb,
    3.6,
    22,
    timestamptz '2026-06-17 07:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000008',
    'a1000000-0000-4000-8000-000000000001',
    'Nokia G22',
    'Repairable budget phone for calls, chat, and light browsing.',
    NULL,
    2.4,
    9,
    timestamptz '2026-06-17 01:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000009',
    'a1000000-0000-4000-8000-000000000001',
    'Honor X8b',
    'Light phone with a slim body and a bright screen.',
    $json${"Display": "6.7\" AMOLED 120Hz", "Processor": "Snapdragon 680", "Battery": "4,500 mAh"}$json$::jsonb,
    4.1,
    18,
    timestamptz '2026-06-17 04:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000010',
    'a1000000-0000-4000-8000-000000000002',
    'iPad Air M2 11"',
    'Thin 11-inch tablet for notes, video, and everyday apps.',
    $json${"Display": "11\" Liquid Retina", "Processor": "Apple M2", "Battery": "Up to 10 hours"}$json$::jsonb,
    NULL,
    0,
    timestamptz '2026-06-17 15:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000011',
    'a1000000-0000-4000-8000-000000000002',
    'Galaxy Tab S9 FE',
    'Fan-edition tablet with an included stylus and water resistance.',
    $json${"Display": "10.9\" LCD 90Hz", "Processor": "Exynos 1380", "Battery": "8,000 mAh"}$json$::jsonb,
    4.5,
    37,
    timestamptz '2026-06-17 11:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000012',
    'a1000000-0000-4000-8000-000000000002',
    'Lenovo Tab M11',
    'Family tablet with a loud speaker and a long battery.',
    $json${"Display": "11\" LCD 90Hz", "Processor": "Helio G88", "Battery": "7,040 mAh"}$json$::jsonb,
    3.8,
    15,
    timestamptz '2026-06-17 06:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000013',
    'a1000000-0000-4000-8000-000000000002',
    'Huawei MatePad 11.5',
    'Productivity tablet with a paper-like display option.',
    $json${"Display": "11.5\" IPS 120Hz", "Processor": "Snapdragon 7 Gen 1", "Battery": "7,700 mAh"}$json$::jsonb,
    NULL,
    0,
    timestamptz '2026-06-17 03:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000014',
    'a1000000-0000-4000-8000-000000000003',
    'LG Dual Inverter 1.5 HP',
    'Wall-mounted split air conditioner in white, sized at 1.5 HP.',
    $json${"Capacity": "1.5 HP", "Type": "Wall-mounted split", "Finish": "White"}$json$::jsonb,
    4.7,
    63,
    timestamptz '2026-06-17 14:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000015',
    'a1000000-0000-4000-8000-000000000003',
    'De''Longhi Dedica Espresso',
    'Compact espresso machine sold in two finishes.',
    $json${"Pump": "15 bar", "Tank": "1.1 L", "Finish": "Steel or black"}$json$::jsonb,
    4.6,
    28,
    timestamptz '2026-06-17 13:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000016',
    'a1000000-0000-4000-8000-000000000003',
    'Tornado Washing Machine',
    'Front-loading washer in two capacities and two finishes.',
    $json${"Type": "Front load", "Spin": "1200 rpm", "Capacity": "7 kg or 8 kg"}$json$::jsonb,
    4.0,
    19,
    timestamptz '2026-06-17 05:00:00+00'
  ),
  (
    'a2000000-0000-4000-8000-000000000017',
    'a1000000-0000-4000-8000-000000000003',
    'Black+Decker Kettle',
    '1.7 liter cordless kettle in black or white.',
    $json${"Capacity": "1.7 L", "Power": "2200 W", "Base": "Cordless"}$json$::jsonb,
    NULL,
    0,
    timestamptz '2026-06-17 02:00:00+00'
  );

INSERT INTO public.product_variants (
  id,
  product_id,
  color,
  storage_or_size,
  price_piasters,
  stock,
  thumbnail_path,
  image_paths
)
VALUES
  -- Galaxy S24 Ultra 5G. Gray 256 has the lower id, so the tied 48,990 price uses its thumbnail.
  -- Black 512 GB is the only stock in 1..5.
  (
    'a3000000-0000-4000-8000-000000000001',
    'a2000000-0000-4000-8000-000000000001',
    'Titanium Gray',
    '256 GB',
    4899000,
    24,
    'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
    ARRAY[
      'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
      'phones/galaxy-s24-ultra-5g/titanium-gray/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000002',
    'a2000000-0000-4000-8000-000000000001',
    'Titanium Gray',
    '512 GB',
    5499000,
    18,
    'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
    ARRAY[
      'phones/galaxy-s24-ultra-5g/titanium-gray/1.png',
      'phones/galaxy-s24-ultra-5g/titanium-gray/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000003',
    'a2000000-0000-4000-8000-000000000001',
    'Titanium Black',
    '256 GB',
    4899000,
    16,
    'phones/galaxy-s24-ultra-5g/titanium-black/1.png',
    ARRAY[
      'phones/galaxy-s24-ultra-5g/titanium-black/1.png',
      'phones/galaxy-s24-ultra-5g/titanium-black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000004',
    'a2000000-0000-4000-8000-000000000001',
    'Titanium Black',
    '512 GB',
    5699000,
    3,
    'phones/galaxy-s24-ultra-5g/titanium-black/1.png',
    ARRAY[
      'phones/galaxy-s24-ultra-5g/titanium-black/1.png',
      'phones/galaxy-s24-ultra-5g/titanium-black/2.png'
    ]
  ),
  -- iPhone 15 Pro. 128 GB and White 512 GB are missing on purpose. White 256 is out of stock.
  (
    'a3000000-0000-4000-8000-000000000005',
    'a2000000-0000-4000-8000-000000000002',
    'Blue Titanium',
    '256 GB',
    5450000,
    20,
    'phones/iphone-15-pro/blue-titanium/1.png',
    ARRAY[
      'phones/iphone-15-pro/blue-titanium/1.png',
      'phones/iphone-15-pro/blue-titanium/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000006',
    'a2000000-0000-4000-8000-000000000002',
    'Blue Titanium',
    '512 GB',
    6150000,
    11,
    'phones/iphone-15-pro/blue-titanium/1.png',
    ARRAY[
      'phones/iphone-15-pro/blue-titanium/1.png',
      'phones/iphone-15-pro/blue-titanium/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000007',
    'a2000000-0000-4000-8000-000000000002',
    'White Titanium',
    '256 GB',
    5450000,
    0,
    'phones/iphone-15-pro/white-titanium/1.png',
    ARRAY[
      'phones/iphone-15-pro/white-titanium/1.png',
      'phones/iphone-15-pro/white-titanium/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000008',
    'a2000000-0000-4000-8000-000000000003',
    'Awesome Navy',
    '128 GB',
    1699000,
    22,
    'phones/galaxy-a55-5g/awesome-navy/1.png',
    ARRAY[
      'phones/galaxy-a55-5g/awesome-navy/1.png',
      'phones/galaxy-a55-5g/awesome-navy/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000009',
    'a2000000-0000-4000-8000-000000000003',
    'Awesome Navy',
    '256 GB',
    1899000,
    14,
    'phones/galaxy-a55-5g/awesome-navy/1.png',
    ARRAY[
      'phones/galaxy-a55-5g/awesome-navy/1.png',
      'phones/galaxy-a55-5g/awesome-navy/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000010',
    'a2000000-0000-4000-8000-000000000003',
    'Awesome Lemon',
    '128 GB',
    1699000,
    12,
    'phones/galaxy-a55-5g/awesome-lemon/1.png',
    ARRAY[
      'phones/galaxy-a55-5g/awesome-lemon/1.png',
      'phones/galaxy-a55-5g/awesome-lemon/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000011',
    'a2000000-0000-4000-8000-000000000003',
    'Awesome Lemon',
    '256 GB',
    1899000,
    10,
    'phones/galaxy-a55-5g/awesome-lemon/1.png',
    ARRAY[
      'phones/galaxy-a55-5g/awesome-lemon/1.png',
      'phones/galaxy-a55-5g/awesome-lemon/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000012',
    'a2000000-0000-4000-8000-000000000004',
    'Midnight Black',
    '128 GB',
    899000,
    30,
    'phones/redmi-note-13/midnight-black/1.png',
    ARRAY[
      'phones/redmi-note-13/midnight-black/1.png',
      'phones/redmi-note-13/midnight-black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000013',
    'a2000000-0000-4000-8000-000000000004',
    'Midnight Black',
    '256 GB',
    999000,
    18,
    'phones/redmi-note-13/midnight-black/1.png',
    ARRAY[
      'phones/redmi-note-13/midnight-black/1.png',
      'phones/redmi-note-13/midnight-black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000014',
    'a2000000-0000-4000-8000-000000000004',
    'Ice Blue',
    '128 GB',
    899000,
    16,
    'phones/redmi-note-13/ice-blue/1.png',
    ARRAY[
      'phones/redmi-note-13/ice-blue/1.png',
      'phones/redmi-note-13/ice-blue/2.png'
    ]
  ),
  -- Nothing Phone (2) 256 GB is the top of the price span, 72,990 EGP.
  (
    'a3000000-0000-4000-8000-000000000015',
    'a2000000-0000-4000-8000-000000000005',
    'White',
    '128 GB',
    4299000,
    12,
    'phones/nothing-phone-2/white/1.png',
    ARRAY[
      'phones/nothing-phone-2/white/1.png',
      'phones/nothing-phone-2/white/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000016',
    'a2000000-0000-4000-8000-000000000005',
    'White',
    '256 GB',
    7299000,
    8,
    'phones/nothing-phone-2/white/1.png',
    ARRAY[
      'phones/nothing-phone-2/white/1.png',
      'phones/nothing-phone-2/white/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000017',
    'a2000000-0000-4000-8000-000000000005',
    'Black',
    '128 GB',
    4299000,
    10,
    'phones/nothing-phone-2/black/1.png',
    ARRAY[
      'phones/nothing-phone-2/black/1.png',
      'phones/nothing-phone-2/black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000018',
    'a2000000-0000-4000-8000-000000000005',
    'Black',
    '256 GB',
    7299000,
    7,
    'phones/nothing-phone-2/black/1.png',
    ARRAY[
      'phones/nothing-phone-2/black/1.png',
      'phones/nothing-phone-2/black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000019',
    'a2000000-0000-4000-8000-000000000006',
    'Wave Green',
    '256 GB',
    1899000,
    20,
    'phones/oppo-reno-11/wave-green/1.png',
    ARRAY[
      'phones/oppo-reno-11/wave-green/1.png',
      'phones/oppo-reno-11/wave-green/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000020',
    'a2000000-0000-4000-8000-000000000006',
    'Silky Black',
    '256 GB',
    1899000,
    15,
    'phones/oppo-reno-11/silky-black/1.png',
    ARRAY[
      'phones/oppo-reno-11/silky-black/1.png',
      'phones/oppo-reno-11/silky-black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000021',
    'a2000000-0000-4000-8000-000000000007',
    'Black',
    '128 GB',
    649000,
    40,
    'phones/realme-c67/black/1.png',
    ARRAY[
      'phones/realme-c67/black/1.png',
      'phones/realme-c67/black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000022',
    'a2000000-0000-4000-8000-000000000007',
    'Sage Green',
    '128 GB',
    649000,
    28,
    'phones/realme-c67/sage-green/1.png',
    ARRAY[
      'phones/realme-c67/sage-green/1.png',
      'phones/realme-c67/sage-green/2.png'
    ]
  ),
  -- Nokia G22 Blue 128 GB is the bottom of the price span, 4,990 EGP.
  (
    'a3000000-0000-4000-8000-000000000023',
    'a2000000-0000-4000-8000-000000000008',
    'Blue',
    '128 GB',
    499000,
    35,
    'phones/nokia-g22/blue/1.png',
    ARRAY[
      'phones/nokia-g22/blue/1.png',
      'phones/nokia-g22/blue/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000024',
    'a2000000-0000-4000-8000-000000000008',
    'Charcoal',
    '128 GB',
    549000,
    26,
    'phones/nokia-g22/charcoal/1.png',
    ARRAY[
      'phones/nokia-g22/charcoal/1.png',
      'phones/nokia-g22/charcoal/2.png'
    ]
  ),
  -- Honor X8b. The cheapest variant is out of stock, so the from-price and thumbnail
  -- come from a row the later selector will not default to. The product stays in stock.
  (
    'a3000000-0000-4000-8000-000000000025',
    'a2000000-0000-4000-8000-000000000009',
    'Midnight Black',
    '128 GB',
    799000,
    0,
    'phones/honor-x8b/midnight-black/1.png',
    ARRAY[
      'phones/honor-x8b/midnight-black/1.png',
      'phones/honor-x8b/midnight-black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000026',
    'a2000000-0000-4000-8000-000000000009',
    'Cyan',
    '128 GB',
    849000,
    15,
    'phones/honor-x8b/cyan/1.png',
    ARRAY[
      'phones/honor-x8b/cyan/1.png',
      'phones/honor-x8b/cyan/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000027',
    'a2000000-0000-4000-8000-000000000009',
    'Cyan',
    '256 GB',
    949000,
    12,
    'phones/honor-x8b/cyan/1.png',
    ARRAY[
      'phones/honor-x8b/cyan/1.png',
      'phones/honor-x8b/cyan/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000028',
    'a2000000-0000-4000-8000-000000000010',
    'Space Gray',
    '128 GB',
    3250000,
    14,
    'tablets/ipad-air-m2-11/space-gray/1.png',
    ARRAY[
      'tablets/ipad-air-m2-11/space-gray/1.png',
      'tablets/ipad-air-m2-11/space-gray/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000029',
    'a2000000-0000-4000-8000-000000000010',
    'Space Gray',
    '256 GB',
    3850000,
    9,
    'tablets/ipad-air-m2-11/space-gray/1.png',
    ARRAY[
      'tablets/ipad-air-m2-11/space-gray/1.png',
      'tablets/ipad-air-m2-11/space-gray/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000030',
    'a2000000-0000-4000-8000-000000000010',
    'Blue',
    '128 GB',
    3250000,
    11,
    'tablets/ipad-air-m2-11/blue/1.png',
    ARRAY[
      'tablets/ipad-air-m2-11/blue/1.png',
      'tablets/ipad-air-m2-11/blue/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000031',
    'a2000000-0000-4000-8000-000000000010',
    'Blue',
    '256 GB',
    3850000,
    8,
    'tablets/ipad-air-m2-11/blue/1.png',
    ARRAY[
      'tablets/ipad-air-m2-11/blue/1.png',
      'tablets/ipad-air-m2-11/blue/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000032',
    'a2000000-0000-4000-8000-000000000011',
    'Gray',
    '128 GB',
    2190000,
    17,
    'tablets/galaxy-tab-s9-fe/gray/1.png',
    ARRAY[
      'tablets/galaxy-tab-s9-fe/gray/1.png',
      'tablets/galaxy-tab-s9-fe/gray/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000033',
    'a2000000-0000-4000-8000-000000000011',
    'Gray',
    '256 GB',
    2490000,
    9,
    'tablets/galaxy-tab-s9-fe/gray/1.png',
    ARRAY[
      'tablets/galaxy-tab-s9-fe/gray/1.png',
      'tablets/galaxy-tab-s9-fe/gray/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000034',
    'a2000000-0000-4000-8000-000000000011',
    'Silver',
    '128 GB',
    2190000,
    13,
    'tablets/galaxy-tab-s9-fe/silver/1.png',
    ARRAY[
      'tablets/galaxy-tab-s9-fe/silver/1.png',
      'tablets/galaxy-tab-s9-fe/silver/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000035',
    'a2000000-0000-4000-8000-000000000012',
    'Luna Grey',
    '128 GB',
    999000,
    21,
    'tablets/lenovo-tab-m11/luna-grey/1.png',
    ARRAY[
      'tablets/lenovo-tab-m11/luna-grey/1.png',
      'tablets/lenovo-tab-m11/luna-grey/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000036',
    'a2000000-0000-4000-8000-000000000012',
    'Luna Grey',
    '256 GB',
    1199000,
    10,
    'tablets/lenovo-tab-m11/luna-grey/1.png',
    ARRAY[
      'tablets/lenovo-tab-m11/luna-grey/1.png',
      'tablets/lenovo-tab-m11/luna-grey/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000037',
    'a2000000-0000-4000-8000-000000000013',
    'Space Gray',
    '128 GB',
    1599000,
    12,
    'tablets/huawei-matepad-11-5/space-gray/1.png',
    ARRAY[
      'tablets/huawei-matepad-11-5/space-gray/1.png',
      'tablets/huawei-matepad-11-5/space-gray/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000038',
    'a2000000-0000-4000-8000-000000000013',
    'Silver',
    '128 GB',
    1599000,
    9,
    'tablets/huawei-matepad-11-5/silver/1.png',
    ARRAY[
      'tablets/huawei-matepad-11-5/silver/1.png',
      'tablets/huawei-matepad-11-5/silver/2.png'
    ]
  ),
  -- LG Dual Inverter 1.5 HP. The only no-option variant. Three images.
  (
    'a3000000-0000-4000-8000-000000000039',
    'a2000000-0000-4000-8000-000000000014',
    NULL,
    NULL,
    2940000,
    14,
    'appliances/lg-dual-inverter-1-5-hp/default/1.png',
    ARRAY[
      'appliances/lg-dual-inverter-1-5-hp/default/1.png',
      'appliances/lg-dual-inverter-1-5-hp/default/2.png',
      'appliances/lg-dual-inverter-1-5-hp/default/3.png'
    ]
  ),
  -- De'Longhi Dedica. Color only, and the only product with every variant at stock 0.
  (
    'a3000000-0000-4000-8000-000000000040',
    'a2000000-0000-4000-8000-000000000015',
    'Brushed Steel',
    NULL,
    1420000,
    0,
    'appliances/delonghi-dedica/brushed-steel/1.png',
    ARRAY[
      'appliances/delonghi-dedica/brushed-steel/1.png',
      'appliances/delonghi-dedica/brushed-steel/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000041',
    'a2000000-0000-4000-8000-000000000015',
    'Matte Black',
    NULL,
    1420000,
    0,
    'appliances/delonghi-dedica/matte-black/1.png',
    ARRAY[
      'appliances/delonghi-dedica/matte-black/1.png',
      'appliances/delonghi-dedica/matte-black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000042',
    'a2000000-0000-4000-8000-000000000016',
    'White',
    '7 kg',
    1299000,
    11,
    'appliances/tornado-washing-machine/white/1.png',
    ARRAY[
      'appliances/tornado-washing-machine/white/1.png',
      'appliances/tornado-washing-machine/white/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000043',
    'a2000000-0000-4000-8000-000000000016',
    'White',
    '8 kg',
    1499000,
    8,
    'appliances/tornado-washing-machine/white/1.png',
    ARRAY[
      'appliances/tornado-washing-machine/white/1.png',
      'appliances/tornado-washing-machine/white/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000044',
    'a2000000-0000-4000-8000-000000000016',
    'Silver',
    '7 kg',
    1349000,
    7,
    'appliances/tornado-washing-machine/silver/1.png',
    ARRAY[
      'appliances/tornado-washing-machine/silver/1.png',
      'appliances/tornado-washing-machine/silver/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000045',
    'a2000000-0000-4000-8000-000000000017',
    'Black',
    '1.7 L',
    549000,
    25,
    'appliances/black-decker-kettle/black/1.png',
    ARRAY[
      'appliances/black-decker-kettle/black/1.png',
      'appliances/black-decker-kettle/black/2.png'
    ]
  ),
  (
    'a3000000-0000-4000-8000-000000000046',
    'a2000000-0000-4000-8000-000000000017',
    'White',
    '1.7 L',
    549000,
    20,
    'appliances/black-decker-kettle/white/1.png',
    ARRAY[
      'appliances/black-decker-kettle/white/1.png',
      'appliances/black-decker-kettle/white/2.png'
    ]
  );

COMMIT;
