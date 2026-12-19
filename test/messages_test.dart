import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:car_service/booking.dart';
import 'package:car_service/car.dart';
import 'package:car_service/models.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  // No settings loaded: Arabic is the default language and the built-in
  // message wording is used.
  test('delivery confirmation and reminder fill every field', () {
    final a = Appointment(
      start: DateTime(2026, 12, 9, 16, 5),
      name: 'Ali',
      phone: '0500000000',
      address: 'Al Malqa, Riyadh',
      staffName: 'Sami',
      orderId: 42,
      kind: 'delivery',
      plate: 'ABJ 1234',
    );
    final confirm = bookingMessage(a);
    final remind = bookingMessage(a, reminder: true);
    for (final m in [confirm, remind]) {
      expect(m, contains('Ali'));
      expect(m, contains('2026/12/09'));
      expect(m, contains('16:05'));
      expect(m, contains('Al Malqa, Riyadh'));
      expect(m, contains('ا ب ح ١٢٣٤'), reason: 'the plate as written in Arabic');
      expect(m, isNot(contains('{')));
      expect(m, isNot(contains('kind_')));
    }
    expect(confirm, isNot(remind));
  });

  test('a booking without a plate or an address leaves no gaps', () {
    final m = bookingMessage(Appointment(start: DateTime(2026, 1, 2, 9), name: 'Mona'));
    expect(m, isNot(contains('{')));
    expect(m, isNot(contains('  ')));
    expect(m, isNot(endsWith(' ')));
  });

  test('car ready and received messages fill every field', () {
    final s = Sale(
      id: 42,
      date: DateTime(2026, 12, 9, 10),
      partyName: 'Huda',
      subtotal: 30,
      total: 30,
      paid: 10,
      bay: '3',
      plate: 'ABJ 1234',
      vehicleName: 'Toyota Camry 2021',
      mileage: 45200,
      dueAt: DateTime(2026, 12, 11, 18),
    );
    final ready = orderMessage(s);
    expect(ready, contains('Huda'));
    expect(ready, contains('ا ب ح ١٢٣٤'));
    expect(ready, contains('20'), reason: 'still due');
    expect(ready, isNot(contains('{')));
    final received = orderMessage(s, key: 'received_msg');
    expect(received, contains('00042'));
    expect(received, contains('45,200'));
    expect(received, contains('2026/12/11'));
    expect(received, isNot(contains('{')));
  });

  test('the service due message fills every field', () {
    final v = Vehicle(
        plate: 'XDR 77', partyName: 'Omar', make: 'Hyundai', model: 'Elantra', nextKm: 60000, nextDate: DateTime(2027, 2, 1));
    final m = dueMessage(v);
    expect(m, contains('Omar'));
    expect(m, contains('60,000'));
    expect(m, contains('2027/02/01'));
    expect(m, isNot(contains('{')));
  });

  test('a vehicle round trips and knows when it is due', () {
    final v = Vehicle(
        plate: 'ABJ 1234',
        partyId: 3,
        make: 'Toyota',
        model: 'Camry',
        year: 2021,
        cls: 'suv',
        fuel: 'hybrid',
        odometer: 45200,
        oil: '0W-20',
        nextKm: 50200,
        nextDate: DateTime(2027, 6, 1));
    final back = Vehicle.fromMap({...v.toMap(), 'id': 9, 'party_name': 'Huda'});
    expect(back.id, 9);
    expect(back.title, 'Toyota Camry 2021');
    expect(back.cls, 'suv');
    expect(back.fuel, 'hybrid');
    expect(back.odometer, 45200);
    expect(back.oil, '0W-20');
    expect(back.nextDate, DateTime(2027, 6, 1));
    expect(back.isDue(DateTime(2027, 5, 28)), isTrue, reason: 'within a week');
    expect(back.isDue(DateTime(2027, 5, 1)), isFalse);
  });

  test('trip end time and map round trip', () {
    final a = Appointment(
        start: DateTime(2026, 12, 9, 23, 30),
        minutes: 45,
        name: 'X',
        staffId: 2,
        orderId: 4,
        address: 'Olaya',
        reminded: true,
        kind: 'delivery');
    expect(a.end, DateTime(2026, 12, 10, 0, 15));
    final b = Appointment.fromMap({...a.toMap(), 'id': 5, 'staff_name': 'Sami'});
    expect(b.id, 5);
    expect(b.minutes, 45);
    expect(b.staffId, 2);
    expect(b.staffName, 'Sami');
    expect(b.orderId, 4);
    expect(b.address, 'Olaya');
    expect(b.reminded, isTrue);
    expect(b.status, 'booked');
    expect(b.kind, 'delivery');
    expect(b.open, isTrue);
    expect(Appointment.fromMap({'start': '2026-01-01T08:00:00.000'}).kind, 'booking');
    expect(Appointment(start: DateTime(2026), name: 'X').bringsCar, isTrue);
    expect(a.bringsCar, isFalse);
  });

  test('a job card line keeps its kind, note, staff member and commission rate', () {
    final it = SaleItem(
        name: 'Brake pads', qty: 1, price: 180, cost: 100, kind: 'part', note: 'front axle', staffId: 3, commissionPct: 12.5);
    final back = SaleItem.fromMap({...it.toMap(), 'staff_name': 'Sara'});
    expect(back.kind, 'part');
    expect(back.note, 'front axle');
    expect(back.staffId, 3);
    expect(back.commissionPct, 12.5);
    expect(back.staffName, 'Sara');
  });

  test('a service has a price per vehicle class and an interval', () {
    final p = Product(name: 'Oil change', price: 30, priceSuv: 40, priceTruck: 80, intervalKm: 5000, intervalMonths: 6);
    expect(p.hasClassPrices, isTrue);
    expect(p.priceOf('car'), 30);
    expect(p.priceOf('suv'), 40);
    expect(p.priceOf('pickup'), 30, reason: 'no pickup price: the car price');
    expect(p.priceOf('truck'), 80);
    expect(p.hasInterval, isTrue);
    final back = Product.fromMap({...p.toMap(), 'id': 1});
    expect(back.priceSuv, 40);
    expect(back.priceTruck, 80);
    expect(back.intervalKm, 5000);
    expect(back.intervalMonths, 6);
    final part = Product(name: 'Oil filter', price: 30, priceSuv: 99, trackStock: true);
    expect(part.isPart, isTrue);
    expect(part.priceOf('suv'), 30, reason: 'a part has one price');
    expect(part.hasClassPrices, isFalse);
  });

  test('the inspection is stored as a small JSON object', () {
    final s = Sale(date: DateTime(2026), subtotal: 0, total: 0, paid: 0, inspection: {'brakes': 'now', 'lights': 'ok'});
    final back = Sale.fromMap({...s.toMap(), 'date': '2026-01-01T00:00:00.000'}, const []);
    expect(back.inspection, {'brakes': 'now', 'lights': 'ok'});
    expect(back.attention, ['brakes']);
    expect(Sale.fromMap({...s.toMap(), 'inspection': 'not json'}, const []).inspection, isEmpty);
  });

  test('the order moves through the board', () {
    Sale o(String st, {bool delivery = false}) =>
        Sale(date: DateTime(2026), subtotal: 1, total: 1, paid: 1, status: st, delivery: delivery);
    expect(o('received').nextStatus, 'working');
    expect(o('working').nextStatus, 'ready');
    expect(o('ready').nextStatus, 'delivered', reason: 'collected at the counter');
    expect(o('ready', delivery: true).nextStatus, 'out');
    expect(o('out', delivery: true).nextStatus, 'delivered');
    expect(o('delivered').nextStatus, isNull);
    final late = Sale(date: DateTime(2026), subtotal: 1, total: 1, paid: 0, dueAt: DateTime(2026, 1, 2));
    expect(late.isLate(DateTime(2026, 1, 3)), isTrue);
    expect(late.isLate(DateTime(2026, 1, 1)), isFalse);
    expect(Sale(id: 7, date: DateTime(2026), subtotal: 0, total: 0, paid: 0).ticket, '00007');
  });

  test('vehicle classes have names', () {
    expect(className('suv'), isNotEmpty);
    expect(className(null), '');
  });
}
