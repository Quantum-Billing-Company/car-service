import 'app_state.dart';
import 'db.dart';
import 'models.dart';

/// A workshop's usual price list, in the app's language: services priced
/// for a car, an SUV, a pickup or van and a truck, with how often they are
/// due again, and the parts and fluids they use, in stock. Prices are a
/// starting point for a shop in Saudi riyals.
Future<void> addSamplePriceList() async {
  final ar = app.rtl;
  String s(String en, String a) => ar ? a : en;
  final oil = s('Oil & fluids', 'الزيوت والسوائل');
  final engine = s('Engine', 'المحرك');
  final brakes = s('Brakes & tyres', 'الفرامل والإطارات');
  final electric = s('Electrical & AC', 'الكهرباء والتكييف');
  final care = s('Wash & care', 'الغسيل والعناية');
  final check = s('Inspection', 'الفحص');
  final parts = s('Parts', 'قطع الغيار');
  // (name, category, car, SUV, pickup/van, truck/bus, every km, every months)
  final services = [
    (s('Oil change (labour)', 'تغيير زيت (أجرة)'), oil, 30.0, 40.0, 40.0, 80.0, 5000.0, 6),
    (s('Engine flush', 'غسيل المحرك من الداخل (فلاش)'), oil, 60.0, 75.0, 75.0, 120.0, 0.0, 0),
    (s('Coolant (radiator water) change', 'تغيير ماء الرديتر (سائل التبريد)'), oil, 70.0, 90.0, 90.0, 150.0, 40000.0, 24),
    (s('Transmission (gear) oil change', 'تغيير زيت القير'), oil, 120.0, 150.0, 150.0, 250.0, 60000.0, 0),
    (s('Brake fluid change', 'تغيير زيت الفرامل'), oil, 80.0, 90.0, 90.0, 140.0, 40000.0, 24),
    (s('Power steering fluid change', 'تغيير زيت الدركسون'), oil, 60.0, 70.0, 70.0, 100.0, 0.0, 0),
    (s('Air filter change', 'تغيير فلتر الهواء'), engine, 15.0, 20.0, 20.0, 30.0, 15000.0, 0),
    (s('AC (cabin) filter change', 'تغيير فلتر المكيف'), electric, 20.0, 25.0, 25.0, 30.0, 15000.0, 0),
    (s('Spark plugs change', 'تغيير البواجي'), engine, 80.0, 120.0, 100.0, 0.0, 40000.0, 0),
    (s('Throttle body cleaning', 'تنظيف بوابة الهواء (الثروتل)'), engine, 60.0, 70.0, 70.0, 90.0, 0.0, 0),
    (s('Fuel injector cleaning', 'تنظيف البخاخات'), engine, 150.0, 180.0, 180.0, 250.0, 0.0, 0),
    (s('Computer diagnosis', 'فحص كمبيوتر'), check, 100.0, 100.0, 100.0, 150.0, 0.0, 0),
    (s('Multi-point inspection', 'فحص شامل'), check, 150.0, 180.0, 180.0, 250.0, 0.0, 0),
    (s('Front brake pads (labour)', 'تغيير فحمات أمامية (أجرة)'), brakes, 60.0, 80.0, 80.0, 120.0, 0.0, 0),
    (s('Brake disc skimming (pair)', 'خرط هوبات (زوج)'), brakes, 80.0, 100.0, 100.0, 140.0, 0.0, 0),
    (s('Wheel alignment', 'ترصيص (وزن أذرعة)'), brakes, 80.0, 100.0, 100.0, 150.0, 0.0, 0),
    (s('Wheel balancing (4 wheels)', 'ترصيص كفرات (وزن 4 إطارات)'), brakes, 60.0, 80.0, 80.0, 120.0, 10000.0, 0),
    (s('Tyre rotation', 'تبديل مواقع الإطارات'), brakes, 40.0, 50.0, 50.0, 80.0, 10000.0, 0),
    (s('Battery check and fitting', 'فحص وتركيب بطارية'), electric, 20.0, 20.0, 20.0, 40.0, 0.0, 0),
    (s('AC gas recharge', 'تعبئة فريون المكيف'), electric, 150.0, 180.0, 180.0, 250.0, 0.0, 0),
    (s('Car wash (outside and inside)', 'غسيل السيارة (داخلي وخارجي)'), care, 35.0, 45.0, 45.0, 80.0, 0.0, 0),
    (s('Engine bay steam cleaning', 'غسيل المكينة بالبخار'), care, 50.0, 60.0, 60.0, 90.0, 0.0, 0),
    (s('Polish', 'تلميع'), care, 150.0, 200.0, 200.0, 0.0, 0.0, 0),
  ];
  for (final x in services) {
    await Db.saveProduct(Product(
      name: x.$1,
      category: x.$2,
      price: x.$3,
      priceSuv: x.$4,
      pricePickup: x.$5,
      priceTruck: x.$6,
      intervalKm: x.$7,
      intervalMonths: x.$8,
    ));
  }
  // (name, sale price, cost, unit, part no.)
  final stock = [
    (s('Engine oil 5W-30 synthetic', 'زيت محرك 5W-30 تخليقي'), 35.0, 22.0, s('L', 'لتر'), 'OIL-5W30'),
    (s('Engine oil 10W-40 semi-synthetic', 'زيت محرك 10W-40 نصف تخليقي'), 25.0, 15.0, s('L', 'لتر'), 'OIL-10W40'),
    (s('Engine oil 15W-40 diesel', 'زيت محرك 15W-40 ديزل'), 22.0, 13.0, s('L', 'لتر'), 'OIL-15W40'),
    (s('Oil filter', 'فلتر زيت'), 30.0, 15.0, s('pc', 'حبة'), 'FLT-OIL'),
    (s('Air filter', 'فلتر هواء'), 60.0, 30.0, s('pc', 'حبة'), 'FLT-AIR'),
    (s('AC (cabin) filter', 'فلتر مكيف'), 50.0, 25.0, s('pc', 'حبة'), 'FLT-AC'),
    (s('Coolant (radiator water)', 'ماء رديتر (سائل تبريد)'), 30.0, 15.0, s('L', 'لتر'), 'CLT-4L'),
    (s('Engine flush additive', 'مادة غسيل المحرك'), 45.0, 20.0, s('can', 'علبة'), 'ADD-FLUSH'),
    (s('Brake fluid DOT 4', 'زيت فرامل DOT 4'), 35.0, 18.0, s('bottle', 'علبة'), 'BRK-DOT4'),
    (s('ATF transmission oil', 'زيت قير أوتوماتيك ATF'), 40.0, 24.0, s('L', 'لتر'), 'ATF'),
    (s('Front brake pads', 'فحمات فرامل أمامية'), 180.0, 100.0, s('set', 'طقم'), 'BRK-PAD-F'),
    (s('Spark plug', 'بوجي'), 35.0, 18.0, s('pc', 'حبة'), 'SPK'),
    (s('Wiper blades (pair)', 'مساحات (زوج)'), 60.0, 30.0, s('pair', 'زوج'), 'WIPER'),
    (s('Battery 70 Ah', 'بطارية 70 أمبير'), 380.0, 280.0, s('pc', 'حبة'), 'BAT-70'),
  ];
  for (final x in stock) {
    await Db.saveProduct(Product(
        name: x.$1, category: parts, price: x.$2, cost: x.$3, unit: x.$4, barcode: x.$5, trackStock: true, stock: 20, lowStock: 4));
  }
  await Db.saveParty(Party(kind: 'S', name: s('Auto parts co. (sample)', 'شركة قطع الغيار (مثال)')));
}
