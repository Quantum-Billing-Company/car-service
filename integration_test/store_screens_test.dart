// Store and website screenshots: fills a demo workshop and opens the main
// screens. Run by .github/workflows/screenshots.yml with
// --dart-define=SHOT_LANG=en or ar.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:car_service/app_state.dart';
import 'package:car_service/db.dart';
import 'package:car_service/device.dart';
import 'package:car_service/main.dart';
import 'package:car_service/models.dart';
import 'package:car_service/samples.dart';
import 'package:car_service/update_check.dart';
import 'package:path_provider/path_provider.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
final ar = lang == 'ar';
String s(String en, String a) => ar ? a : en;

Future<void> seed() async {
  await app.set('lang', lang);
  await app.set('store_name', s('Al Waha Auto Service', 'مركز الواحة لصيانة السيارات'));
  await app.set('country', 'SA');
  await app.set('currency', s('SAR', 'ر.س'));
  await app.set('tax_mode', 'inclusive');
  await app.set('tax_rate', '15');
  await app.set('sound', '0');
  await app.set('multi_staff', '1');
  await app.set('delivery_fee', '50');
  await addSamplePriceList();
  final products = await Db.products();
  Product p(String en, String a) => products.firstWhere((x) => x.name == s(en, a));

  final me = Staff(name: s('Huda Al-Harbi', 'هدى الحربي'), role: 'manager');
  final driver = Staff(name: s('Sami Ahmed', 'سامي أحمد'), role: 'driver');
  final tech = Staff(name: s('Rafiq Islam', 'رفيق إسلام'), role: 'technician', commission: 5);
  await Db.saveStaff(me);
  await Db.saveStaff(driver);
  await Db.saveStaff(tech);
  await Db.saveStaff(Staff(name: s('Joseph Cruz', 'جوزيف كروز'), role: 'technician'));
  await Db.saveStaff(Staff(name: s('Majed Al-Ghamdi', 'ماجد الغامدي'), role: 'advisor'));
  await app.set('main_staff_id', '${me.id}');

  final now = DateTime.now();
  final clients = <Party>[];
  final cars = <Vehicle>[];
  for (final (name, phone, address, plate, make, model, year, cls, km, next) in [
    (s('Omar Al-Qahtani', 'عمر القحطاني'), '0551234567', s('Al Nakheel, Riyadh', 'النخيل، الرياض'), 'ABJ 1234', 'Toyota',
        'Camry', 2021, 'car', 45200.0, 30),
    (s('Fatimah Al-Zahrani', 'فاطمة الزهراني'), '0559876543', s('Al Malqa, Riyadh', 'الملقا، الرياض'), 'RSD 5821', 'Hyundai',
        'Tucson', 2022, 'suv', 31800.0, -3),
    (s('Al Noor Rent a Car', 'النور لتأجير السيارات'), '0503344556', s('Olaya, Riyadh', 'العليا، الرياض'), 'KLN 907', 'Nissan',
        'Patrol', 2023, 'suv', 62400.0, 2),
    (s('Khalid Al-Shehri', 'خالد الشهري'), '0541122334', null, 'XTE 3310', 'Toyota', 'Hilux', 2020, 'pickup', 118300.0, 60),
    (s('Noura Al-Otaibi', 'نورة العتيبي'), '0567788990', s('Hittin, Riyadh', 'حطين، الرياض'), 'GHN 44', 'Kia', 'Sportage',
        2024, 'suv', 12900.0, 90),
  ]) {
    final c = Party(kind: 'C', name: name, phone: phone, address: address);
    await Db.saveParty(c);
    clients.add(c);
    final v = Vehicle(
        plate: plate,
        partyId: c.id,
        make: make,
        model: model,
        year: year,
        cls: cls,
        odometer: km,
        nextKm: km + 5000,
        nextDate: now.add(Duration(days: next)));
    await Db.saveVehicle(v);
    cars.add(v);
  }
  await Db.topUp(clients[0].id!, 500, 50);
  await Db.saveParty(Party(kind: 'S', name: s('Gulf Auto Parts', 'الخليج لقطع الغيار')));

  final oilChange = p('Oil change (labour)', 'تغيير زيت (أجرة)');
  final oil = p('Engine oil 5W-30 synthetic', 'زيت محرك 5W-30 تخليقي');
  final filter = p('Oil filter', 'فلتر زيت');
  final flush = p('Engine flush', 'غسيل المحرك من الداخل (فلاش)');
  final coolant = p('Coolant (radiator water) change', 'تغيير ماء الرديتر (سائل التبريد)');
  final water = p('Coolant (radiator water)', 'ماء رديتر (سائل تبريد)');
  final pads = p('Front brake pads (labour)', 'تغيير فحمات أمامية (أجرة)');
  final padSet = p('Front brake pads', 'فحمات فرامل أمامية');
  final alignment = p('Wheel alignment', 'ترصيص (وزن أذرعة)');
  final ac = p('AC gas recharge', 'تعبئة فريون المكيف');
  final orders = [
    (0, 'received', true, false, [(oilChange, 1.0), (oil, 5.0), (filter, 1.0), (flush, 1.0)]),
    (1, 'working', false, false, [(coolant, 1.0), (water, 6.0), (ac, 1.0)]),
    (2, 'working', false, true, [(pads, 1.0), (padSet, 1.0), (alignment, 1.0)]),
    (3, 'ready', false, false, [(oilChange, 1.0), (p('Engine oil 15W-40 diesel', 'زيت محرك 15W-40 ديزل'), 7.0), (filter, 1.0)]),
    (4, 'ready', false, true, [(p('Car wash (outside and inside)', 'غسيل السيارة (داخلي وخارجي)'), 1.0), (oilChange, 1.0), (oil, 4.0)]),
    (0, 'delivered', false, false, [(oilChange, 1.0), (oil, 5.0), (filter, 1.0)]),
  ];
  for (final (i, (c, status, express, delivery, lines)) in orders.indexed) {
    final v = cars[c];
    final items = [
      for (final (prod, qty) in lines)
        SaleItem(
            productId: prod.id,
            name: prod.name,
            qty: qty,
            price: prod.priceOf(v.cls),
            cost: prod.cost,
            kind: prod.isPart ? 'part' : 'labor',
            staffId: prod.isPart ? null : tech.id,
            commissionPct: prod.isPart ? 0 : 5),
      if (delivery) SaleItem(name: tr('delivery_fee'), qty: 1, price: 50, cost: 0),
    ];
    final total = items.fold<double>(0, (a, x) => a + x.qty * x.price);
    final tax = total - total / 1.15;
    final mileage = status == 'delivered' ? v.odometer - 5100 : v.odometer + 40;
    await Db.saveSale(Sale(
      date: status == 'delivered' ? now.subtract(const Duration(days: 170)) : now.subtract(Duration(hours: 6 - i)),
      partyId: clients[c].id,
      staffId: me.id,
      subtotal: total - tax,
      tax: tax,
      total: total,
      paid: status == 'delivered' ? total : (i.isEven ? total : 0),
      method: 'cash',
      status: status,
      express: express,
      delivery: delivery,
      address: delivery ? clients[c].address : null,
      bay: status == 'delivered' ? null : '${i + 1}',
      dueAt: now.add(Duration(hours: express ? 1 : 2 + i)),
      vehicleId: v.id,
      plate: v.plate,
      vehicleName: v.title,
      mileage: mileage,
      nextKm: mileage + 5000,
      nextDate: v.nextDate,
      inspection: i == 0
          ? {'engine_oil': 'now', 'coolant': 'ok', 'brakes': 'soon', 'tyres': 'ok', 'battery': 'ok', 'lights': 'ok'}
          : const {},
      note: i == 2 ? s('Noise from the front wheels when braking', 'صوت من الكفرات الأمامية عند الفرامل') : null,
      items: items,
    ));
  }
  final day = DateTime(now.year, now.month, now.day);
  await Db.saveAppointment(Appointment(
      start: day.add(const Duration(hours: 9, minutes: 30)), name: clients[3].name, partyId: clients[3].id,
      staffId: tech.id, kind: 'booking', vehicleId: cars[3].id, plate: cars[3].plate,
      note: s('Oil change and computer diagnosis', 'تغيير زيت وفحص كمبيوتر')));
  await Db.saveAppointment(Appointment(
      start: day.add(const Duration(hours: 12, minutes: 30)), name: clients[1].name, partyId: clients[1].id,
      staffId: driver.id, kind: 'pickup', address: clients[1].address, vehicleId: cars[1].id, plate: cars[1].plate));
  await Db.saveAppointment(Appointment(
      start: day.add(const Duration(hours: 17)), name: clients[4].name, partyId: clients[4].id, staffId: driver.id,
      kind: 'delivery', address: clients[4].address, vehicleId: cars[4].id, plate: cars[4].plate));
  await Db.saveExpense(Expense(date: now.subtract(const Duration(days: 1)), category: s('Parts and oil', 'قطع غيار وزيوت'), amount: 1420));
  await app.set('onboarded', '1');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store screens $lang', (t) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/store_shots_$lang.db');
    if (f.existsSync()) f.deleteSync();
    Db.overridePath = f.path;
    Device.overrideDir = dir.path;
    await Device.load();
    await app.load();
    await seed();

    await t.pumpWidget(const CarServiceApp());
    await binding.convertFlutterSurfaceToImage();

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }

    var n = 0;
    Future<void> shot(String name) async {
      await settle();
      n++;
      await binding.takeScreenshot('${lang}_${n.toString().padLeft(2, '0')}_$name');
    }

    Future<void> home() async {
      navKey.currentState?.popUntil((r) => r.isFirst);
      await settle();
    }

    Future<bool> open(String label) async {
      final f = find.text(label);
      if (f.evaluate().isEmpty) return false;
      await t.tap(f.last);
      await settle();
      return true;
    }

    await shot('home');
    if (await open(tr('new_order'))) {
      for (final name in [
        s('Oil change (labour)', 'تغيير زيت (أجرة)'),
        s('Engine flush', 'غسيل المحرك من الداخل (فلاش)'),
        s('Coolant (radiator water) change', 'تغيير ماء الرديتر (سائل التبريد)'),
      ]) {
        final g = find.text(name);
        if (g.evaluate().isNotEmpty) {
          await t.tap(g.first);
          await settle();
        }
      }
      await shot('new_order');
    }
    await home();
    if (await open(tr('orders'))) {
      await shot('orders');
      if (await open(s('Omar Al-Qahtani', 'عمر القحطاني'))) await shot('order');
    }
    await home();
    for (final (k, name) in [
      ('vehicles', 'vehicles'),
      ('schedule', 'schedule'),
      ('clients', 'clients'),
      ('products', 'price_list'),
      ('reports', 'reports'),
    ]) {
      if (await open(tr(k))) await shot(name);
      await home();
    }
  });
}
