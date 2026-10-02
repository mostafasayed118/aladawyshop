// Mock data for pack_app — extracted from aladawypack.com (2026-09-29,
// owner-consented mirror; provenance docs/aladawypack-analysis.md).
//
// Bag Builder wizard option sets (site /build/). Split out of
// mock_data.dart (TASK 35).

import '../domain/pack_models.dart';

/// Bag Builder wizard option sets (site /build/ — phase 3 screens).
final buildOptions = (
  layers: <BuildOption>[
    BuildOption('1', 'طبقة واحدة', 'One layer'),
    BuildOption('2', 'طبقتان', 'Two layers'),
    BuildOption('3', 'ثلاث طبقات', 'Three layers'),
    BuildOption('4', 'أربع طبقات', 'Four layers'),
    BuildOption('multi', 'متعدد', 'Multi-layer'),
    BuildOption('unsure', 'مش متأكد — انصحوني', 'Not sure — advise me'),
  ],
  shapes: <BuildOption>[
    BuildOption('side-gusset', 'بوش جانبي الطيّات', 'Side gusset pouch'),
    BuildOption('flat-box-bottom', 'قاع مسطح / بوكس', 'Flat / box bottom'),
    BuildOption('stand-up', 'كيس واقف', 'Stand-up pouch'),
    BuildOption(
      'flat-drip-coffee',
      'كيس قهوة flat / drip',
      'Flat or drip coffee bag',
    ),
    BuildOption('spout', 'كيس بصنبور', 'Spout pouch'),
  ],
  quantities: <BuildOption>[
    BuildOption('2500', '2,500', '2,500'),
    BuildOption('4500', '4,500', '4,500'),
    BuildOption('6500', '6,500', '6,500'),
    BuildOption('8500', '8,500', '8,500'),
    BuildOption('10000', '10,000', '10,000'),
    BuildOption('15000', '15,000', '15,000'),
    BuildOption('25000', '25,000', '25,000'),
    BuildOption('50000', '50,000', '50,000'),
    BuildOption('75000', '75,000', '75,000'),
    BuildOption('100000', '100,000', '100,000'),
    BuildOption('150000', '150,000', '150,000'),
    BuildOption('200000', '200,000', '200,000'),
    BuildOption('200000+', '200,000+', '200,000+'),
  ],
  materialFamilies: <BuildOption>[
    BuildOption(
      'foil-barrier',
      'حاجز فويل',
      'Foil barrier',
      'أطول shelf life — ستاندرد القهوة وحساس الأكسجين',
      'The longest shelf life — standard for coffee and oxygen-sensitive products',
    ),
    BuildOption(
      'recyclable-mono',
      'مادة واحدة قابلة للتدوير',
      'Recyclable mono-material',
      'عائلة بوليمر واحدة — يذهب للتدوير لا للردم',
      'A single polymer family — recycling stream, not landfill',
    ),
    BuildOption(
      'biodegradable',
      'قابل للتحلل',
      'Biodegradable',
      'تركيبات compostable للعلامات اللي النهاية جزء من رسالتها',
      'Compostable structures where end-of-life is part of the proposition',
    ),
  ],
  finishes: <BuildOption>[
    BuildOption('gloss', 'لامع', 'Gloss laminate'),
    BuildOption('matte', 'مطفي', 'Matte laminate'),
    BuildOption('soft-touch-matte', 'مطفي ناعم الملمس', 'Soft-touch matte'),
    BuildOption('natural-kraft', 'كرافت طبيعي', 'Natural kraft'),
    BuildOption('white-kraft', 'كرافت أبيض', 'White kraft'),
    BuildOption('rice-paper', 'ورق أرز', 'Rice paper'),
    BuildOption(
      'matte-spot-gloss',
      'مطفي مع لمعان موضعي',
      'Matte with spot gloss',
    ),
    BuildOption('metallised', 'ميتاليزد', 'Metallised'),
  ],
  sizes: <BuildOption>[
    BuildOption('10g', '10 جرام', '10g'),
    BuildOption('25g', '25 جرام', '25g'),
    BuildOption('50g', '50 جرام', '50g'),
    BuildOption('100g', '100 جرام', '100g'),
    BuildOption('250g', '250 جرام', '250g'),
    BuildOption('500g', '500 جرام', '500g'),
    BuildOption('1kg', '1 كجم', '1kg'),
    BuildOption('2kg', '2 كجم', '2kg'),
    BuildOption('5kg', '5 كجم', '5kg'),
    BuildOption('10kg', '10 كجم', '10kg'),
    BuildOption('20kg', '20 كجم', '20kg'),
    BuildOption('custom', 'مقاس مخصص', 'Custom size'),
  ],
  extras: <BuildOption>[
    BuildOption('zipper', 'سحّاب', 'Zipper'),
    BuildOption('degassing-valve', 'صمام تنفيس', 'Degassing valve'),
    BuildOption('tear-notch', 'قطع فتح', 'Tear notch'),
    BuildOption('hang-hole', 'ثقب تعليق بلاستيك', 'Plastic hang hole'),
    BuildOption('laser-scoring', 'تخريم ليزر', 'Laser scoring'),
    BuildOption('tin-tie', 'سلك ربط (tin tie)', 'Tin tie'),
  ],
);
