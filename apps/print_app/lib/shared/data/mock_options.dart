// Mock builder options for print_app — one aggregate per file (CA-11):
// these feed the future quote wizard, the same shape pack_app's
// mock_build_options.dart established.

import '../domain/print_models.dart';

/// The four wizard option groups, in step order.
final printOptionGroups = <PrintOptionGroup>[
  const PrintOptionGroup('paper', 'الورقة', 'Paper', [
    PrintOption(
      'coated300',
      'كوشيه 300جم',
      'Coated 300gsm',
      'كروت وغلاف',
      'Cards & covers',
    ),
    PrintOption(
      'offset120',
      'أوفست 120جم',
      'Offset 120gsm',
      'ورق رسمي وفلايرز',
      'Letterheads & flyers',
    ),
    PrintOption(
      'ncr',
      'NCR كربون بلاستيك',
      'Carbonless NCR',
      'دفاتر مرقمة',
      'Numbered books',
    ),
    PrintOption(
      'vinyl',
      'فينيل',
      'Vinyl',
      'ستيكرز وواجهات',
      'Stickers & signage',
    ),
  ]),
  const PrintOptionGroup('size', 'المقاس', 'Size', [
    PrintOption('a6', 'A6', 'A6'),
    PrintOption('a5', 'A5', 'A5'),
    PrintOption('a4', 'A4', 'A4'),
    PrintOption('a3', 'A3', 'A3'),
    PrintOption('custom', 'مقاس مخصوص', 'Custom size'),
  ]),
  const PrintOptionGroup('finish', 'التشطيب', 'Finish', [
    PrintOption('none', 'بدون تشطيب', 'No finishing'),
    PrintOption('gloss', 'تغليف لامع', 'Gloss laminate'),
    PrintOption('matte', 'تغليف مات', 'Matte laminate'),
    PrintOption('spotUv', 'سبوت UV', 'Spot UV'),
  ]),
  const PrintOptionGroup('quantity', 'الكمية', 'Quantity', [
    PrintOption('q100', '١٠٠ نسخة', '100 copies'),
    PrintOption('q500', '٥٠٠ نسخة', '500 copies'),
    PrintOption('q1000', '١٠٠٠ نسخة', '1,000 copies'),
    PrintOption('q5000', '٥٠٠٠ نسخة', '5,000 copies'),
  ]),
];
