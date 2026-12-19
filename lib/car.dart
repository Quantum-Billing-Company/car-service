import 'app_state.dart';
import 'db.dart';
import 'models.dart';
import 'plate.dart';

/// A Saudi VAT registration number: 15 digits that start and end with 3.
bool validSaudiVat(String? v) => RegExp(r'^3\d{13}3$').hasMatch((v ?? '').trim());

DateTime _at(DateTime day, String hhmm) {
  final parts = hhmm.split(':');
  final h = int.tryParse(parts.first) ?? 0;
  final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return DateTime(day.year, day.month, day.day, h, m);
}

/// Whether [start]..[start]+[minutes] falls on the staff member's working day and hours.
bool withinHours(Staff s, DateTime start, int minutes) {
  if (!s.days.contains(start.weekday)) return false;
  final from = _at(start, s.from);
  var to = _at(start, s.to);
  if (!to.isAfter(from)) to = to.add(const Duration(days: 1)); // hours past midnight
  final end = start.add(Duration(minutes: minutes));
  return !start.isBefore(from) && !end.isAfter(to);
}

/// When a car taken in at [from] is promised: the turnaround in Settings
/// (express or normal), rounded up to the next half hour.
DateTime promisedAt(DateTime from, {bool express = false}) {
  final t = from.add(Duration(hours: express ? app.expressHours : app.readyHours));
  final half = DateTime(t.year, t.month, t.day, t.hour, t.minute < 30 ? 0 : 30);
  return half == t ? t : half.add(const Duration(minutes: 30));
}

/// The express surcharge on [amount] at the percent in Settings.
double expressOf(double amount) => amount <= 0 ? 0 : r2(amount * app.expressPct / 100);

/// The staff member who takes a car in when nobody chooses: the main one.
Future<Staff?> defaultStaff() async {
  final list = await Db.staff();
  if (list.isEmpty) return null;
  return list.where((d) => d.id == app.mainStaffId).firstOrNull ?? list.first;
}

/// A vehicle class in the app's language: "SUV / 4x4" etc.
String className(String? c) => c == null ? '' : tr('vc_$c');

/// The plate as written for the customer: the Arabic side of a Saudi plate
/// when the app is in Arabic, the Latin one otherwise.
String plateFor(String? plate) => plateText(plate, arabic: app.rtl);

/// The next service after a job on [products] at [mileage] on [day]: the
/// shortest interval of the services done, or the shop's usual one. Returns
/// (km, date); km 0 or date null when not set.
(double, DateTime?) nextService(Iterable<Product> products, double mileage, DateTime day) {
  final withInterval = products.where((p) => p.hasInterval).toList();
  double km;
  int months;
  if (withInterval.isEmpty) {
    km = app.nextKmDefault;
    months = app.nextMonthsDefault;
  } else {
    final kms = withInterval.where((p) => p.intervalKm > 0).map((p) => p.intervalKm);
    final ms = withInterval.where((p) => p.intervalMonths > 0).map((p) => p.intervalMonths);
    km = kms.isEmpty ? 0 : kms.reduce((a, b) => a < b ? a : b);
    months = ms.isEmpty ? 0 : ms.reduce((a, b) => a < b ? a : b);
  }
  final nextKm = km > 0 && mileage > 0 ? (mileage + km).roundToDouble() : 0.0;
  final nextDate = months > 0 ? DateTime(day.year, day.month + months, day.day) : null;
  return (nextKm, nextDate);
}

String _fill(String template, Map<String, String> fields) {
  var s = template;
  fields.forEach((k, v) => s = s.replaceAll('{$k}', v));
  return s.replaceAll(RegExp(r' {2,}'), ' ').trim();
}

String get _store => app.storeName.isEmpty ? tr('app') : app.storeName;

/// The "your car is ready" text for [s], from the shop's own wording in
/// Settings or the built-in one.
/// Fields: {name} {ticket} {store} {total} {due} {plate} {vehicle} {mileage} {bay} {date}.
String orderMessage(Sale s, {String key = 'ready_msg'}) {
  final template = app.get(key).isEmpty ? tr(key) : app.get(key);
  return _fill(template, {
    'name': s.partyName ?? '',
    'ticket': s.ticket,
    'store': _store,
    'total': app.money(s.total),
    'due': app.money(s.due > 0.004 ? s.due : 0),
    'plate': plateFor(s.plate),
    'vehicle': s.vehicleName ?? '',
    'mileage': s.mileage > 0 ? app.km(s.mileage) : '',
    'bay': s.bay ?? '',
    'date': s.dueAt == null ? '' : app.dateTime(s.dueAt!),
  });
}

/// The "your car is due for its service" text for [v], from the shop's own
/// wording in Settings or the built-in one.
/// Fields: {name} {plate} {vehicle} {store} {phone} {next_km} {next_date}.
String dueMessage(Vehicle v) {
  final template = app.get('due_msg').isEmpty ? tr('due_msg') : app.get('due_msg');
  return _fill(template, {
    'name': v.partyName ?? '',
    'plate': plateFor(v.plate),
    'vehicle': v.title,
    'store': _store,
    'phone': app.storePhone,
    'next_km': v.nextKm > 0 ? app.km(v.nextKm) : '',
    'next_date': v.nextDate == null ? '' : app.date(v.nextDate!),
  });
}
