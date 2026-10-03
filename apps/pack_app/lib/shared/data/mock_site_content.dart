// Mock data for pack_app — extracted from aladawypack.com (2026-09-29,
// owner-consented mirror; provenance docs/aladawypack-analysis.md).
// Images are the site's own webp assets; bundling (offline-first, like
// shop_app D1) is a separate approved task — until then load via network.
//
// Site content: numbers, contact, layers, partners, people, process,
// presses, substrates, suppliers. Split out of mock_data.dart (TASK 35).

import '../domain/pack_models.dart';

const _site = 'https://aladawypack.com';
String _partnerLogo(String slug) =>
    '$_site/wp-content/themes/aladawy-pack/assets/partners/$slug.webp';

const siteNumbers = SiteNumbers(
  foundedYear: 1971,
  capacityTonsPerYear: 4500,
  printColors: 10,
  maxWebWidthMm: 1270,
);

/// Plant/factory photos — the site hero collage band (rotogravure rolls,
/// film inspection, press operator, quality control). Bundled 1:1 under
/// assets/pack/factory/ (offline-first; see PackAssetPrefixes).
final factoryPhotos = <String>[
  '$_site/wp-content/themes/aladawy-pack/assets/factory/rotogravure-rolls.webp',
  '$_site/wp-content/themes/aladawy-pack/assets/factory/film-inspection.webp',
  '$_site/wp-content/themes/aladawy-pack/assets/factory/press-operator.webp',
  '$_site/wp-content/themes/aladawy-pack/assets/factory/quality-control.webp',
];

/// Direct channels from the site footer/contact page (data, not UI copy).
const packContact = (
  phone: '+20 100 099 6057',
  email: 'info@aladawypack.com',
  instagram: 'aladawypack',
  facebookUrl: 'https://www.facebook.com/share/1LEYpKUDbn/',
);

const laminateLayers = <LaminateLayer>[
  LaminateLayer(1, 'BOPP', 'سطح الطباعة', 'Print surface'),
  LaminateLayer(2, 'PET', 'المتانة الميكانيكية', 'Mechanical strength'),
  LaminateLayer(3, 'ALU', 'حاجز الأكسجين والضوء', 'Oxygen & light barrier'),
  LaminateLayer(4, 'BOPA', 'مقاومة الثقب', 'Puncture resistance'),
  LaminateLayer(5, 'LDPE', 'طبقة اللحام الحراري', 'Heat-seal layer'),
  LaminateLayer(6, 'LLDPE', 'طبقة اللحام الحراري', 'Heat-seal layer'),
  LaminateLayer(7, 'HDPE', 'طبقة اللحام الحراري', 'Heat-seal layer'),
];

/// 50 shelf brands (site marquee; logoUrl null = text-only on the site).
final partners = <Partner>[
  Partner('Abo El Seed', _partnerLogo('abo-el-seed')),
  Partner('Al Baron Mall'),
  Partner('Al Taawon Feeds'),
  Partner('Amman Foods', _partnerLogo('amman-foods')),
  Partner('Baron'),
  Partner('Blue Fish', _partnerLogo('blue-fish')),
  Partner('Covertina', _partnerLogo('covertina')),
  Partner('Dream Bisko', _partnerLogo('dream-bisko')),
  Partner('French Fries', _partnerLogo('french-fries')),
  Partner('Gerselly'),
  Partner('Green Foods', _partnerLogo('green-foods')),
  Partner('Koffie Art'),
  Partner('Ojeen', _partnerLogo('ojeen')),
  Partner('Severus', _partnerLogo('severus')),
  Partner('Snack Shack'),
  Partner('Tie House', _partnerLogo('th-monogram')),
  Partner('Volcano'),
  Partner('Al Haramain', _partnerLogo('al-haramain')),
  Partner('Al Yemeni Café', _partnerLogo('al-yemeni-cafe')),
  Partner('Astra Grains'),
  Partner('Bershka', _partnerLogo('bershka')),
  Partner('Chill Out', _partnerLogo('chill-out')),
  Partner('Dettol', _partnerLogo('dettol')),
  Partner('El Rashidi El Mizan', _partnerLogo('el-rashidi-el-mizan')),
  Partner('Funny Bunny', _partnerLogo('funny-bunny')),
  Partner('Golden Spoon'),
  Partner('Isla', _partnerLogo('isla')),
  Partner('Missvo', _partnerLogo('missvo')),
  Partner('Rbon', _partnerLogo('rbon')),
  Partner('Shoe & Shoe', _partnerLogo('shoe-and-shoe')),
  Partner('Star Pasta'),
  Partner('Town Team'),
  Partner('Al Bahr Al Ahmar'),
  Partner('Al Nawras'),
  Partner('Alamrety'),
  Partner('Bantalony', _partnerLogo('bantalony')),
  Partner('Bistecca'),
  Partner('Cottonil', _partnerLogo('cottonil')),
  Partner('Dice', _partnerLogo('dice')),
  Partner('Food Rush', _partnerLogo('food-rush')),
  Partner('Galal Coffee', _partnerLogo('galal-coffee')),
  Partner('Goodroots', _partnerLogo('goodroots')),
  Partner('Junior', _partnerLogo('junior')),
  Partner('Mykix'),
  Partner('Regina', _partnerLogo('regina')),
  Partner('Sima', _partnerLogo('sima')),
  Partner('Suchi Snacks', _partnerLogo('suchi-snacks')),
  Partner('Vibes'),
];

const leadership = <Person>[
  Person(
    'الأستاذ ثروت العدوي',
    'Mr. Tharwat Aladawy',
    'المؤسس ورئيس مجلس الإدارة',
    'Founder & Chairman',
    'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/leadership/founder.webp',
  ),
  Person(
    'المهندس محمد ثروت العدوي',
    'Eng. Mohamed Tharwat Aladawy',
    'الرئيس التنفيذي للمجموعة',
    'Group CEO',
    'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/leadership/ceo.webp',
  ),
  Person(
    'الأستاذ أحمد ثروت العدوي',
    'Mr. Ahmed Tharwat Aladawy',
    'نائب رئيس مجلس الإدارة — التسويق والمبيعات والتصدير',
    'Vice Chairman — Marketing, Sales & Export',
    'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/leadership/vice-chairman.webp',
  ),
];

const management = <Person>[
  Person(
    'د. طارق النشار',
    'Dr. Tarek Elnashar',
    'المدير العام — استشاري تشغيلي وفني',
    'General Manager — operational & technical consultant',
  ),
  Person(
    'إبراهيم أبو الخير',
    'Mr. Ibrahim Abu Al-Khair',
    'المدير المالي',
    'Chief Financial Officer',
  ),
  Person('علي سمير', 'Mr. Ali Samir', 'مدير المبيعات', 'Sales Manager'),
  Person(
    'ياسر إبراهيم',
    'Mr. Yasser Ibrahim',
    'مدير التسويق',
    'Marketing Manager',
  ),
  Person(
    'م. محمد أياد',
    'Eng. Mohamed Ayad',
    'مراقبة الجودة',
    'Quality Control',
  ),
  Person('عماد السيد', 'Mr. Imad Al-Sayed', 'مدير التصدير', 'Export Manager'),
  Person('محمد يونس', 'Mr. Mohamed Younes', 'سلسلة الإمداد', 'Supply Chain'),
  Person(
    'خالد حجازي',
    'Mr. Khaled Hegazy',
    'مدير الإنتاج',
    'Production Manager',
  ),
];

/// The "How it is made" line — four steps under one roof.
const processSteps = <ProcessStep>[
  ProcessStep(
    1,
    'التصميم الإبداعي وما قبل الطباعة',
    'Creative design & pre-packing',
    'تصميمات مبتكرة تركّز على العلامة، وفصل الألوان والتراب والبروفات داخليًا — ما توافق عليه على الشاشة هو ما يخرج من الماكينة.',
    'Brand-focused designs; colour separation, trapping and cylinder proofing in-house — what you approve on screen is what comes off the press.',
    'Pre-press داخلي',
    'In-house pre-press',
  ),
  ProcessStep(
    2,
    'طباعة عالية الجودة',
    'High-quality printing',
    'روتوجرافير وفلكسو بأكثر من 10 ألوان وتشطيبات لامع ومطفي وورنيش موضعي.',
    'Rotogravure and flexo presses, 10+ colours, glossy, matte and spot varnish finishes.',
    'روتوجرافير للتشغيلات الطويلة؛ فلكسو للأقصر',
    'Rotogravure for long runs; flexo for shorter ones',
  ),
  ProcessStep(
    3,
    'هندسة خامات متينة',
    'Durable material engineering',
    'تلدين بدون مذيبات حتى 1270 مم، وتغليف بالبثق ثنائي الفوهة حتى 1250 مم.',
    'Solventless lamination to 1270 mm; dual-die extrusion coating to 1250 mm.',
    'بدون مذيبات — بدون رائحة متبقية',
    'Solventless — no retained odour',
  ),
  ProcessStep(
    4,
    'التصنيع',
    'Manufacturing',
    '4,500 طن سنويًا عبر ثلاثة مصانع، تُحوَّل إلى رولات أو 15 شكل كيس.',
    '4,500 tonnes a year across three plants, converting to rolls or fifteen bag formats.',
    '6 خطوط أكياس + 3 خطوط كون',
    '6 bag lines + 3 cone lines',
  ),
];

const presses = <PressSpec>[
  PressSpec(
    'rotogravure',
    'روتوجرافير',
    'Rotogravure',
    'أسطوانات محفورة ودقة فوتوغرافية ولون ثابت عبر مئة ألف متر — مطبعة التشغيلات الطويلة.',
    'Engraved cylinders, photographic fidelity, colour that holds across a hundred thousand metres.',
    {'colors': '10+', 'webWidth': '1270 mm', 'speed': '350 m/min'},
  ),
  PressSpec(
    'flexo',
    'فلكسو',
    'Flexo',
    'كليشيهات فوتوبوليمر وتغيير سريع — مطبعة التشغيلات الأقصر وسرعة الوصول للرف.',
    'Photopolymer plates and fast changeovers — for shorter runs and speed to shelf.',
    {'colors': '6+', 'webWidth': '1270 mm'},
  ),
];

const substrateGroups = <SubstrateGroup>[
  SubstrateGroup('بولي أوليفينات', 'Polyolefins', [
    'BOPP',
    'CPP',
    'WCPP',
    'LDPE',
    'LLDPE',
    'HDPE',
  ]),
  SubstrateGroup('بوليستر وبولي أميد', 'Polyester & polyamide', [
    'PET',
    'BOPA',
    'PVC shrink film',
  ]),
  SubstrateGroup('رقائق الألومنيوم', 'Aluminium foil', [
    'ALU soft',
    'ALU hard',
  ]),
  SubstrateGroup('أفلام ميتاليزد', 'Metallised film', ['METPET', 'METBOPP']),
  SubstrateGroup('ورق ولامينيتات ورقية', 'Paper & paper laminates', [
    'Paper',
    'Paper/ALU',
    'Paper/PE/ALU',
    'Paper/PE/ALU/PE',
  ]),
];

const supplierGroups = <SupplierGroup>[
  SupplierGroup('عالميون', 'International', [
    'Gindal',
    'Uflex Films',
    'GBA',
    'Coime',
    'Morcheme',
    'Henkel',
    'Sun Chemicals',
    'Sigwerk',
    'Shenhuo',
    'Xiamen',
    'Wanji',
    'Yantai Donghai',
  ]),
  SupplierGroup('مصريون', 'Egyptian', [
    'Uflex Egypt',
    'Ico Pack',
    'Egywrap',
    'Taghleeph (TI)',
    'Convipack',
    'Egy-Plast',
    'Sofi Pack',
    'Alkodes',
    'BCI',
    'Egel',
    'Inkana',
    'Misr Italia',
  ]),
];
