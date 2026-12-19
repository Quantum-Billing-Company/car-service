import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:car_service/app_state.dart';
import 'package:car_service/car.dart';
import 'package:car_service/db.dart';
import 'package:car_service/models.dart';
import 'package:car_service/plate.dart';
import 'package:car_service/print_docs.dart';
import 'package:car_service/samples.dart';
import 'package:car_service/screens/sell.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A job card's life on a real SQLite file: the car checked in with its
/// odometer, paying on collection, prepaid credit, the board, cancelling,
/// the next service, and the cart's sums.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Party huda;
  late Vehicle camry;

  setUpAll(() async {
    await initializeDateFormatting();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = Directory.systemTemp.createTempSync('car');
    Db.overridePath = '${dir.path}/car.db';
    await app.load();
    await app.set('lang', 'en');
    await app.set('sound', '0');
    await app.set('country', 'SA');
    await addSamplePriceList();
    huda = Party(kind: 'C', name: 'Huda', phone: '0551234567', address: 'Al Malqa');
    await Db.saveParty(huda);
    camry = Vehicle(plate: 'ابح ١٢٣٤', partyId: huda.id, make: 'Toyota', model: 'Camry', year: 2021, odometer: 40000);
    await Db.saveVehicle(camry);
  });

  Future<Party> customer() async => (await Db.party(huda.id!))!;

  Sale order({double total = 30, double paid = 0, String method = 'credit', DateTime? due, double mileage = 45200}) =>
      Sale(
        date: DateTime.now(),
        partyId: huda.id,
        subtotal: total,
        total: total,
        paid: paid,
        method: method,
        dueAt: due,
        vehicleId: camry.id,
        plate: camry.plate,
        vehicleName: camry.title,
        mileage: mileage,
        items: [
          SaleItem(productId: 1, name: 'Oil change (labour)', qty: 1, price: 30, cost: 0, kind: 'labor'),
          SaleItem(productId: 24, name: 'Engine oil 5W-30', qty: 4, price: 35, cost: 22, kind: 'part', note: '4 L'),
          SaleItem(name: 'Express surcharge', qty: 1, price: 2, cost: 0),
        ],
      );

  test('plates: Saudi plates typed in Arabic or Latin are one plate', () {
    expect(cleanPlate('ابح ١٢٣٤', saudi: true), 'ABJ 1234');
    expect(cleanPlate('1234 abj', saudi: true), 'ABJ 1234');
    expect(cleanPlate('a-b-j 1234', saudi: true), 'ABJ 1234');
    expect(plateKey('ا ب ح 1234', saudi: true), 'ABJ1234');
    expect(cleanPlate('س ص ع ١٢٣', saudi: false), 'س ص ع 123', reason: 'other countries keep their letters');
    final sp = saudiPlate('ABJ 1234')!;
    expect(sp.$3, 'ا ب ح');
    expect(sp.$4, '١٢٣٤');
    expect(saudiPlate('ABC 1234'), isNull, reason: 'C is not a Saudi plate letter');
    expect(plateText('ABJ 1234', arabic: true), 'ا ب ح ١٢٣٤');
  });

  test('the sample price list has services per class with intervals, and parts in stock', () async {
    final all = await Db.products();
    final services = await Db.products(parts: false);
    expect(services.length, greaterThan(15));
    expect(services.any((p) => p.hasClassPrices), isTrue);
    final oil = services.firstWhere((p) => p.name.startsWith('Oil change'));
    expect(oil.intervalKm, 5000);
    expect(oil.priceOf('suv'), greaterThan(oil.priceOf('car')));
    expect(services.any((p) => p.name.contains('flush')), isTrue);
    expect(services.any((p) => p.name.contains('Coolant')), isTrue);
    expect((await Db.products(parts: true)).every((p) => p.trackStock), isTrue);
    expect(all.length, greaterThan(services.length));
    expect(await Db.categories(), contains('Oil & fluids'));
  });

  test('a vehicle is found by its plate however it is typed', () async {
    expect(camry.plate, 'ABJ 1234');
    expect((await Db.vehicleByPlate('abj1234'))?.id, camry.id);
    expect((await Db.vehicleByPlate('ا ب ح ١٢٣٤'))?.id, camry.id);
    expect((await Db.vehicles(q: '1234')).single.id, camry.id);
    expect((await Db.vehicles(q: 'camry')).single.id, camry.id);
    expect((await Db.parties('C', q: 'ABJ1234')).single.id, huda.id, reason: 'customers are found by plate');
  });

  test('a job card paid on collection moves the odometer and the next service', () async {
    final id = await Db.saveSale(order()..nextKm = 50200..nextDate = DateTime(2027, 6, 1));
    final s = (await Db.sale(id))!;
    expect(s.status, 'received');
    expect(s.mileage, 45200);
    expect(s.plate, 'ABJ 1234');
    expect(s.items[1].note, '4 L');
    expect(s.items[1].kind, 'part');
    expect((await customer()).balance, 30);
    final v = (await Db.vehicle(camry.id!))!;
    expect(v.odometer, 45200);
    expect(v.nextKm, 50200);
    expect(v.nextDate, DateTime(2027, 6, 1));
    expect(v.lastVisit, isNotNull);

    await Db.setOrderStatus(id, 'working');
    await Db.setOrderStatus(id, 'ready');
    expect((await Db.sale(id))!.readyAt, isNotNull);
    await Db.payOrder(id, 50, 'cash'); // more than due: only the due is taken
    final paid = (await Db.sale(id))!;
    expect(paid.paid, 30);
    expect(paid.due, 0);
    expect((await customer()).balance, 0);
    await Db.setOrderStatus(id, 'delivered');
    final done = (await Db.sale(id))!;
    expect(done.deliveredAt, isNotNull);
    expect(done.open, isFalse);
    expect(await Db.collected(DateTime(2000), DateTime(2100)), greaterThanOrEqualTo(30));
    // A lower reading later never winds the vehicle's odometer back.
    await Db.saveSale(order(mileage: 1000));
    expect((await Db.vehicle(camry.id!))!.odometer, 45200);
    expect((await Db.vehicleHistory(camry.id!)).length, greaterThanOrEqualTo(2));
  });

  test('the inspection and the next service are kept on the job card and the vehicle', () async {
    final id = await Db.saveSale(order());
    await Db.setInspection(id, {'brakes': 'now', 'tyres': 'soon', 'battery': 'ok'});
    final s = (await Db.sale(id))!;
    expect(s.inspection['brakes'], 'now');
    expect(s.attention, ['tyres', 'brakes']);
    await Db.setNextService(id, 51000, DateTime(2027, 7, 1));
    expect((await Db.sale(id))!.nextKm, 51000);
    expect((await Db.vehicle(camry.id!))!.nextKm, 51000);
  });

  test('vehicles due for their service', () async {
    final old = Vehicle(plate: 'XDR 77', partyId: huda.id, nextDate: DateTime.now().subtract(const Duration(days: 3)));
    await Db.saveVehicle(old);
    final due = await Db.vehicles(due: true);
    expect(due.map((v) => v.id), contains(old.id));
    expect(due.map((v) => v.id), isNot(contains(camry.id)), reason: 'its service is months away');
    expect((await Db.board()).dueVehicles, greaterThanOrEqualTo(1));
    await Db.setReminded(old.id!);
    expect((await Db.vehicle(old.id!))!.remindedForNext, isTrue);
    final msg = dueMessage((await Db.vehicle(old.id!))!);
    expect(msg, contains('Huda'));
    expect(msg, contains('XDR 77'));
  });

  test('prepaid credit pays job cards and the bonus is credit too', () async {
    // Settle what earlier job cards left owing.
    final owed = (await customer()).balance;
    if (owed > 0) await Db.addPayment(huda.id!, owed, 'settled');
    await Db.topUp(huda.id!, 100, 20);
    expect((await customer()).credit, 120);
    final a = await Db.saveSale(order(total: 30, paid: 30, method: 'wallet'));
    expect((await Db.sale(a))!.due, 0);
    expect((await customer()).credit, 90);
    final b = await Db.saveSale(order(total: 40));
    expect((await customer()).credit, 50, reason: 'the debt nets against the credit');
    await Db.payOrder(b, 40, 'wallet');
    expect((await Db.sale(b))!.due, 0);
    expect((await customer()).credit, 50, reason: 'already counted');
    await Db.voidSale(a);
    expect((await customer()).credit, 80);
    await Db.voidSale(b);
    expect((await customer()).credit, 120);
    final ledger = await Db.partyLedger(await customer());
    expect(ledger.where((r) => r['type'] == 'topup').length, 1);
    expect(ledger.where((r) => r['type'] == 'bonus').length, 1);
  });

  test('the board counts and finds job cards by number, phone, bay and plate', () async {
    final late = await Db.saveSale(order(due: DateTime.now().subtract(const Duration(hours: 2))));
    final ready = await Db.saveSale(order());
    await Db.setOrderStatus(ready, 'ready');
    await Db.setBay(ready, 'B-3');
    final b = await Db.board();
    expect(b.late, greaterThanOrEqualTo(1));
    expect(b.ready, greaterThanOrEqualTo(1));
    expect(b.received, greaterThanOrEqualTo(1));
    final inShop = await Db.orders(statuses: ['received', 'working']);
    expect(inShop.first.id, late, reason: 'late job cards first');
    expect((await Db.orders(q: '0551234567')).length, greaterThanOrEqualTo(2));
    expect((await Db.orders(q: 'B-3')).single.id, ready);
    expect((await Db.orders(q: 'abj 1234')).length, greaterThanOrEqualTo(2));
    expect((await Db.orderByCode('JOB$ready'))?.id, ready);
    expect((await Db.orderByCode(ticketOf(ready)))?.id, ready);
    expect((await Db.orderByCode('ا ب ح ١٢٣٤'))?.vehicleId, camry.id, reason: 'an open job card of the plate');
    expect(await Db.orderByCode('nothing'), isNull);
  });

  test('cancelling a job card reverses its debt and cancels its delivery', () async {
    final before = (await customer()).balance;
    final id = await Db.saveSale(order(total: 25, paid: 5, method: 'cash'));
    await Db.saveAppointment(Appointment(start: DateTime.now(), name: 'Huda', kind: 'delivery', orderId: id));
    expect((await customer()).balance, before + 20);
    await Db.voidSale(id);
    expect((await customer()).balance, before);
    expect((await Db.orderAppointments(id)).single.status, 'cancelled');
  });

  test('a customer is found by phone, whatever its format', () async {
    expect((await Db.customerByPhone('+966 55 123 4567'))?.id, huda.id);
    expect(await Db.customerByPhone('+966 55 123 4567', except: huda.id), isNull);
  });

  test('a vehicle with job cards is hidden, not deleted', () async {
    final spare = Vehicle(plate: 'KLN 5', partyId: huda.id);
    await Db.saveVehicle(spare);
    await Db.deleteVehicle(spare.id!);
    expect(await Db.vehicle(spare.id!), isNull);
    await Db.deleteVehicle(camry.id!);
    expect((await Db.vehicleHistory(camry.id!)), isNotEmpty);
    expect(await Db.vehicleByPlate('ABJ 1234'), isNull);
  });

  test('the cart: class prices, express on labour, delivery, discount and tax', () async {
    await app.set('express_pct', '50');
    await app.set('tax_mode', 'exclusive');
    await app.set('tax_rate', '15');
    final change = Product(id: 1, name: 'Oil change', price: 30, priceSuv: 40, intervalKm: 5000, intervalMonths: 6);
    final flush = Product(id: 2, name: 'Engine flush', price: 60);
    final oil = Product(id: 99, name: 'Oil 5W-30', price: 35, trackStock: true, stock: 50);
    final c = Cart();
    c.add(change);
    c.add(flush);
    c.add(oil, qty: 4);
    c.add(oil);
    expect(c.lines.length, 3, reason: 'the same item merges');
    expect(c.itemsTotal, 30 + 60 + 35 * 5);
    c.setVehicle(Vehicle(plate: 'ABJ 1', cls: 'suv', odometer: 1000));
    expect(c.laborTotal, 40 + 60, reason: 'SUV price; the flush has none, so the car price');
    expect(c.partsTotal, 175);
    c.express = true;
    expect(c.expressFee, 50, reason: 'half of the labour, not the parts');
    c.delivery = true;
    c.deliveryFee = 10;
    expect(c.subtotal, 275 + 50 + 10);
    c.discountPct = true;
    c.discountValue = 10;
    expect(c.discount, 27.5);
    expect(c.total, r2((335 - 27.5) * 1.15));
    final items = c.items();
    expect(items.where((i) => i.kind == null).length, 2, reason: 'the express and delivery lines');
    expect(items.where((i) => i.kind == 'part').single.qty, 5);
    expect(items.fold(0.0, (a, i) => a + i.total), c.subtotal);
    c.mileage = 45000;
    final (km, date) = c.next;
    expect(km, 50000, reason: 'the oil change is due 5000 km later');
    expect(date, isNotNull);
    c.nextKm = 48000;
    expect(c.next.$1, 48000, reason: 'typed in, it stays');
    await app.set('tax_mode', 'none');
  });

  test('next service: the shortest interval of the services done, or the usual one', () async {
    final day = DateTime(2026, 12, 7);
    final a = Product(name: 'Oil change', intervalKm: 5000, intervalMonths: 6);
    final b = Product(name: 'Coolant', intervalKm: 40000, intervalMonths: 24);
    expect(nextService([a, b], 45000, day), (50000.0, DateTime(2027, 6, 7)));
    await app.set('next_km', '10000');
    await app.set('next_months', '12');
    expect(nextService([Product(name: 'Wash')], 45000, day), (55000.0, DateTime(2027, 12, 7)));
    expect(nextService([a], 0, day).$1, 0, reason: 'no odometer, no next reading');
  });

  test('promised time: rounded up to the half hour, express sooner', () async {
    await app.set('ready_hours', '3');
    await app.set('express_hours', '1');
    final t = DateTime(2026, 12, 7, 10, 20);
    expect(promisedAt(t), DateTime(2026, 12, 7, 13, 30));
    expect(promisedAt(t, express: true), DateTime(2026, 12, 7, 11, 30));
    expect(promisedAt(DateTime(2026, 12, 7, 10)), DateTime(2026, 12, 7, 13));
  });

  test('the customer statement builds', () async {
    final pdf = await statementPdf(await customer());
    expect(String.fromCharCodes(pdf.sublist(0, 5)), '%PDF-');
  });
}
