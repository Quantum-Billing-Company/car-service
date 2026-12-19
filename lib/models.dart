import 'dart:convert';

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
DateTime? _dt(Object? v) => v == null || (v as String).isEmpty ? null : DateTime.tryParse(v);
String? _s(String? v) => (v ?? '').trim().isEmpty ? null : v!.trim();

/// The vehicle classes a workshop prices its labour by: a car (sedan or
/// hatchback), an SUV or 4x4, a pickup or van, and a truck or bus.
const vehicleClasses = ['car', 'suv', 'pickup', 'truck'];

/// Fuel types recorded on a vehicle.
const fuelTypes = ['petrol', 'diesel', 'hybrid', 'electric'];

/// An item on the price list: a service (an oil change, an engine flush, a
/// coolant change, brake pads fitted...) priced per vehicle class, or a part
/// the workshop keeps in stock (engine oil, filters, coolant, wipers,
/// batteries). A service can say how often it is due again, in kilometres
/// and months, which sets the vehicle's next service.
class Product {
  int? id;
  String name;

  /// Part number or barcode.
  String? barcode;
  String? category;

  /// The price for a car (sedan); the only price of a part.
  double price;

  /// A service's price for an SUV, a pickup or van and a truck or bus;
  /// 0 = the same as for a car.
  double priceSuv;
  double pricePickup;
  double priceTruck;
  double cost;
  double stock;
  String? unit;
  double lowStock;

  /// A part kept in stock.
  bool trackStock;

  /// A service due again after this many kilometres or months (0 = not set).
  double intervalKm;
  int intervalMonths;

  Product({
    this.id,
    required this.name,
    this.barcode,
    this.category,
    this.price = 0,
    this.priceSuv = 0,
    this.pricePickup = 0,
    this.priceTruck = 0,
    this.cost = 0,
    this.stock = 0,
    this.unit,
    this.lowStock = 0,
    this.trackStock = false,
    this.intervalKm = 0,
    this.intervalMonths = 0,
  });

  bool get isLow => trackStock && stock <= lowStock;

  /// A part kept in stock, as opposed to a service (labour).
  bool get isPart => trackStock;

  /// Has its own price for a bigger vehicle.
  bool get hasClassPrices => !trackStock && (priceSuv > 0 || pricePickup > 0 || priceTruck > 0);

  /// Sets the vehicle's next service when it is done.
  bool get hasInterval => intervalKm > 0 || intervalMonths > 0;

  /// The price for a vehicle of class [cls] (car, suv, pickup, truck).
  double priceOf(String? cls) {
    if (trackStock) return price;
    final v = switch (cls) {
      'suv' => priceSuv,
      'pickup' => pricePickup,
      'truck' => priceTruck,
      _ => price,
    };
    return v > 0 ? v : price;
  }

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int?,
        name: m['name'] as String,
        barcode: m['barcode'] as String?,
        category: m['category'] as String?,
        price: _d(m['price']),
        priceSuv: _d(m['price_suv']),
        pricePickup: _d(m['price_pickup']),
        priceTruck: _d(m['price_truck']),
        cost: _d(m['cost']),
        stock: _d(m['stock']),
        unit: m['unit'] as String?,
        lowStock: _d(m['low_stock']),
        trackStock: (m['track_stock'] as int? ?? 0) == 1,
        intervalKm: _d(m['interval_km']),
        intervalMonths: (m['interval_months'] as num?)?.toInt() ?? 0,
      );

  Map<String, Object?> toMap() => {
        'name': name,
        'barcode': (barcode ?? '').isEmpty ? null : barcode,
        'category': (category ?? '').isEmpty ? null : category,
        'price': price,
        'price_suv': priceSuv,
        'price_pickup': pricePickup,
        'price_truck': priceTruck,
        'cost': cost,
        'stock': stock,
        'unit': unit,
        'low_stock': lowStock,
        'track_stock': trackStock ? 1 : 0,
        'interval_km': intervalKm,
        'interval_months': intervalMonths,
      };
}

/// A customer (kind 'C') or a supplier ('S').
class Party {
  int? id;
  String kind;
  String name;
  String? phone;
  String? email;

  /// Where to collect and return the car.
  String? address;

  /// Preferences, e.g. "always genuine parts, call before extra work".
  String? note;

  /// Positive: the customer owes the shop (we owe a supplier). Negative:
  /// prepaid credit the customer can spend on job cards.
  double balance;

  /// Customer number, given automatically.
  String? code;

  /// Commercial registration and VAT numbers, for a business customer
  /// (a fleet, a rental company, a delivery company).
  String? crNo;
  String? vatNo;

  /// Who to deal with at a business.
  String? contact;

  /// A standing discount on every job card, in percent (0 = none).
  double discountPct;

  Party({
    this.id,
    required this.kind,
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.note,
    this.balance = 0,
    this.code,
    this.crNo,
    this.vatNo,
    this.contact,
    this.discountPct = 0,
  });

  bool get isClient => kind == 'C';
  bool get isBusiness => (crNo ?? '').isNotEmpty || (vatNo ?? '').isNotEmpty;

  /// Prepaid money the customer can spend on job cards.
  double get credit => balance < 0 ? -balance : 0;

  factory Party.fromMap(Map<String, Object?> m) => Party(
        id: m['id'] as int?,
        kind: m['kind'] as String,
        name: m['name'] as String,
        phone: m['phone'] as String?,
        email: m['email'] as String?,
        address: m['address'] as String?,
        note: m['note'] as String?,
        balance: _d(m['balance']),
        code: m['code'] as String?,
        crNo: m['cr_no'] as String?,
        vatNo: m['vat_no'] as String?,
        contact: m['contact'] as String?,
        discountPct: _d(m['discount_pct']),
      );

  Map<String, Object?> toMap() => {
        'kind': kind,
        'name': name,
        'phone': phone,
        'email': email,
        'address': address,
        'note': note,
        'balance': balance,
        'code': _s(code),
        'cr_no': _s(crNo),
        'vat_no': _s(vatNo),
        'contact': _s(contact),
        'discount_pct': discountPct,
      };
}

/// A customer's vehicle: its plate, what it is, its odometer and when its
/// next service is due.
class Vehicle {
  int? id;
  int? partyId;

  /// The owner, for display.
  String? partyName;
  String? partyPhone;

  /// The plate as written in Latin letters and digits, e.g. "ABJ 1234".
  String plate;
  String? make;
  String? model;
  int? year;
  String? color;

  /// Chassis number (VIN).
  String? vin;

  /// car, suv, pickup or truck: which price the labour is charged at.
  String cls;

  /// petrol, diesel, hybrid or electric.
  String fuel;

  /// The last odometer reading, in km.
  double odometer;

  /// The oil it takes, e.g. "5W-30 synthetic, 4.5 L".
  String? oil;

  /// When the next service is due: at this odometer reading or on this day.
  double nextKm;
  DateTime? nextDate;
  String? note;

  /// The last job card's date, for display.
  DateTime? lastVisit;

  /// When a service reminder was last sent.
  DateTime? reminded;

  Vehicle({
    this.id,
    this.partyId,
    this.partyName,
    this.partyPhone,
    required this.plate,
    this.make,
    this.model,
    this.year,
    this.color,
    this.vin,
    this.cls = 'car',
    this.fuel = 'petrol',
    this.odometer = 0,
    this.oil,
    this.nextKm = 0,
    this.nextDate,
    this.note,
    this.lastVisit,
    this.reminded,
  });

  /// A reminder was sent for the service now due (after the last visit).
  bool get remindedForNext => reminded != null && (lastVisit == null || reminded!.isAfter(lastVisit!));

  /// "Toyota Camry 2021".
  String get title => [make, model, if (year != null) '$year'].where((x) => (x ?? '').trim().isNotEmpty).join(' ');

  /// The service is due: the day has come or is within [days] days.
  bool isDue([DateTime? now, int days = 7]) {
    if (nextDate == null) return false;
    final n = now ?? DateTime.now();
    return !nextDate!.isAfter(DateTime(n.year, n.month, n.day + days));
  }

  factory Vehicle.fromMap(Map<String, Object?> m) => Vehicle(
        id: m['id'] as int?,
        partyId: m['party_id'] as int?,
        partyName: m['party_name'] as String?,
        partyPhone: m['party_phone'] as String?,
        plate: m['plate'] as String? ?? '',
        make: m['make'] as String?,
        model: m['model'] as String?,
        year: (m['year'] as num?)?.toInt(),
        color: m['color'] as String?,
        vin: m['vin'] as String?,
        cls: m['cls'] as String? ?? 'car',
        fuel: m['fuel'] as String? ?? 'petrol',
        odometer: _d(m['odometer']),
        oil: m['oil'] as String?,
        nextKm: _d(m['next_km']),
        nextDate: _dt(m['next_date']),
        note: m['note'] as String?,
        lastVisit: _dt(m['last_visit']),
        reminded: _dt(m['reminded']),
      );

  Map<String, Object?> toMap() => {
        'party_id': partyId,
        'plate': plate.trim(),
        'make': _s(make),
        'model': _s(model),
        'year': year,
        'color': _s(color),
        'vin': _s(vin),
        'cls': cls,
        'fuel': fuel,
        'odometer': odometer,
        'oil': _s(oil),
        'next_km': nextKm,
        'next_date': nextDate?.toIso8601String(),
        'note': _s(note),
      };
}

/// One line of a job card: a service (labour) or a part.
class SaleItem {
  int? productId;
  String name;
  double qty;
  double price;
  double cost;

  /// labor or part; null for charges such as express or delivery.
  String? kind;

  /// The part number, the side (front left) or what was found.
  String? note;

  /// Who did the work (optional), the staff member's commission rate at the
  /// time of the sale, and their name for display.
  int? staffId;
  double commissionPct;
  String? staffName;

  SaleItem({
    this.productId,
    required this.name,
    required this.qty,
    required this.price,
    required this.cost,
    this.kind,
    this.note,
    this.staffId,
    this.commissionPct = 0,
    this.staffName,
  });

  double get total => qty * price;

  factory SaleItem.fromMap(Map<String, Object?> m) => SaleItem(
        productId: m['product_id'] as int?,
        name: m['name'] as String,
        qty: _d(m['qty']),
        price: _d(m['price']),
        cost: _d(m['cost']),
        kind: m['kind'] as String?,
        note: m['note'] as String?,
        staffId: m['staff_id'] as int?,
        commissionPct: _d(m['commission_pct']),
        staffName: m['staff_name'] as String?,
      );

  Map<String, Object?> toMap() => {
        'product_id': productId,
        'name': name,
        'qty': qty,
        'price': price,
        'cost': cost,
        'kind': kind,
        'note': _s(note),
        'staff_id': staffId,
        'commission_pct': commissionPct,
      };
}

/// The points of the multi-point check done when a car comes in.
const inspectionPoints = [
  'engine_oil',
  'coolant',
  'brake_fluid',
  'transmission_fluid',
  'power_steering',
  'battery',
  'tyres',
  'brakes',
  'lights',
  'wipers',
  'air_filter',
  'ac',
];

/// How each point was found: ok, soon (needs attention soon) or now (needs work now).
const inspectionStates = ['ok', 'soon', 'now'];

/// A job card: the car checked in with its odometer, the services and parts,
/// and the invoice. It moves from received to in progress, ready, out for
/// delivery and delivered.
class Sale {
  int? id;
  DateTime date;
  int? partyId;
  String? partyName;
  String? partyPhone;
  double subtotal;
  double discount;
  double service;
  double tax;
  double total;
  double paid;

  /// cash, card, transfer, credit (pay later) or wallet (prepaid credit).
  String method;

  /// What the customer asked for or noticed ("noise when braking").
  String? note;
  bool voided;
  List<SaleItem> items;

  /// The staff member who took the car in (the service advisor).
  int? staffId;
  String? staffName;

  /// received, working, ready, out (for delivery) or delivered.
  String status;

  /// When the car was promised.
  DateTime? dueAt;

  /// Express: done first and charged extra.
  bool express;

  /// The express surcharge included in the subtotal.
  double expressFee;

  /// The bay or lift the car is on, e.g. "3".
  String? bay;

  /// Returned to the customer's address rather than collected.
  bool delivery;
  String? address;

  /// The delivery charge included in the subtotal.
  double deliveryFee;

  /// When it was ready and when it left the shop.
  DateTime? readyAt;
  DateTime? deliveredAt;

  /// The vehicle, with its plate and name as they were on the day.
  int? vehicleId;
  String? plate;
  String? vehicleName;

  /// The odometer when the car came in, in km.
  double mileage;

  /// The next service: at this odometer reading or on this day.
  double nextKm;
  DateTime? nextDate;

  /// The multi-point check: point -> ok, soon or now.
  Map<String, String> inspection;

  Sale({
    this.id,
    required this.date,
    this.partyId,
    this.partyName,
    this.partyPhone,
    required this.subtotal,
    this.discount = 0,
    this.service = 0,
    this.tax = 0,
    required this.total,
    required this.paid,
    this.method = 'cash',
    this.note,
    this.voided = false,
    this.items = const [],
    this.staffId,
    this.staffName,
    this.status = 'received',
    this.dueAt,
    this.express = false,
    this.expressFee = 0,
    this.bay,
    this.delivery = false,
    this.address,
    this.deliveryFee = 0,
    this.readyAt,
    this.deliveredAt,
    this.vehicleId,
    this.plate,
    this.vehicleName,
    this.mileage = 0,
    this.nextKm = 0,
    this.nextDate,
    Map<String, String>? inspection,
  }) : inspection = inspection ?? {};

  static const statuses = ['received', 'working', 'ready', 'out', 'delivered'];

  /// What the customer still owes on this job card.
  double get due => total - paid;

  /// Still in the shop or on its way.
  bool get open => !voided && status != 'delivered';

  /// Past its promised time and not ready yet.
  bool isLate([DateTime? now]) =>
      open && (status == 'received' || status == 'working') && dueAt != null && dueAt!.isBefore(now ?? DateTime.now());

  /// The next step on the board, or null when it is done.
  String? get nextStatus {
    if (!open) return null;
    final i = statuses.indexOf(status);
    if (i < 0 || i >= statuses.length - 1) return null;
    final next = statuses[i + 1];
    // Collected at the workshop: ready goes straight to delivered.
    if (next == 'out' && !delivery) return 'delivered';
    return next;
  }

  /// The job number printed on the receipt and the sticker.
  String get ticket => ticketOf(id);

  /// Points that need work now or soon, in the usual order.
  List<String> get attention => [for (final p in inspectionPoints) if ((inspection[p] ?? 'ok') != 'ok') p];

  factory Sale.fromMap(Map<String, Object?> m, List<SaleItem> items) => Sale(
        id: m['id'] as int?,
        date: DateTime.parse(m['date'] as String),
        partyId: m['party_id'] as int?,
        partyName: m['party_name'] as String?,
        partyPhone: m['party_phone'] as String?,
        subtotal: _d(m['subtotal']),
        discount: _d(m['discount']),
        service: _d(m['service']),
        tax: _d(m['tax']),
        total: _d(m['total']),
        paid: _d(m['paid']),
        method: (m['method'] as String?) ?? 'cash',
        note: m['note'] as String?,
        voided: (m['voided'] as int? ?? 0) == 1,
        items: items,
        staffId: m['staff_id'] as int?,
        staffName: m['staff_name'] as String?,
        status: (m['status'] as String?) ?? 'received',
        dueAt: _dt(m['due_at']),
        express: (m['express'] as int? ?? 0) == 1,
        expressFee: _d(m['express_fee']),
        bay: m['bay'] as String?,
        delivery: (m['delivery'] as int? ?? 0) == 1,
        address: m['address'] as String?,
        deliveryFee: _d(m['delivery_fee']),
        readyAt: _dt(m['ready_at']),
        deliveredAt: _dt(m['delivered_at']),
        vehicleId: m['vehicle_id'] as int?,
        plate: m['plate'] as String?,
        vehicleName: m['vehicle_name'] as String?,
        mileage: _d(m['mileage']),
        nextKm: _d(m['next_km']),
        nextDate: _dt(m['next_date']),
        inspection: decodeInspection(m['inspection'] as String?),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'date': date.toIso8601String(),
        'party_id': partyId,
        'subtotal': subtotal,
        'discount': discount,
        'service': service,
        'tax': tax,
        'total': total,
        'paid': paid,
        'method': method,
        'note': note,
        'staff_id': staffId,
        'status': status,
        'due_at': dueAt?.toIso8601String(),
        'express': express ? 1 : 0,
        'express_fee': expressFee,
        'bay': _s(bay),
        'delivery': delivery ? 1 : 0,
        'address': _s(address),
        'delivery_fee': deliveryFee,
        'ready_at': readyAt?.toIso8601String(),
        'delivered_at': deliveredAt?.toIso8601String(),
        'vehicle_id': vehicleId,
        'plate': _s(plate),
        'vehicle_name': _s(vehicleName),
        'mileage': mileage,
        'next_km': nextKm,
        'next_date': nextDate?.toIso8601String(),
        'inspection': encodeInspection(inspection),
      };
}

/// The inspection as stored: a small JSON object, or null when nothing was checked.
String? encodeInspection(Map<String, String> m) => m.isEmpty ? null : jsonEncode(m);

Map<String, String> decodeInspection(String? s) {
  if ((s ?? '').isEmpty) return {};
  try {
    return {for (final e in (jsonDecode(s!) as Map).entries) '${e.key}': '${e.value}'};
  } catch (_) {
    return {};
  }
}

/// A job number as printed: five digits, e.g. 00042.
String ticketOf(int? id) => '${id ?? 0}'.padLeft(5, '0');

class PurchaseItem {
  int? productId;
  String name;
  double qty;
  double cost;

  PurchaseItem({this.productId, required this.name, required this.qty, required this.cost});

  double get total => qty * cost;

  factory PurchaseItem.fromMap(Map<String, Object?> m) => PurchaseItem(
      productId: m['product_id'] as int?, name: m['name'] as String, qty: _d(m['qty']), cost: _d(m['cost']));

  Map<String, Object?> toMap() => {'product_id': productId, 'name': name, 'qty': qty, 'cost': cost};
}

/// A bill from a supplier: oil, filters, brake pads, batteries and other parts.
class Purchase {
  int? id;
  DateTime date;
  int? partyId;
  String? partyName;
  double total;
  double paid;
  String? note;
  List<PurchaseItem> items;

  Purchase({
    this.id,
    required this.date,
    this.partyId,
    this.partyName,
    required this.total,
    required this.paid,
    this.note,
    this.items = const [],
  });

  factory Purchase.fromMap(Map<String, Object?> m, List<PurchaseItem> items) => Purchase(
        id: m['id'] as int?,
        date: DateTime.parse(m['date'] as String),
        partyId: m['party_id'] as int?,
        partyName: m['party_name'] as String?,
        total: _d(m['total']),
        paid: _d(m['paid']),
        note: m['note'] as String?,
        items: items,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'date': date.toIso8601String(),
        'party_id': partyId,
        'total': total,
        'paid': paid,
        'note': note,
      };
}

/// A running cost: rent, electricity, water, salaries, tools and equipment.
class Expense {
  int? id;
  DateTime date;
  String? category;
  double amount;
  String? note;

  Expense({this.id, required this.date, this.category, required this.amount, this.note});

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int?,
        date: DateTime.parse(m['date'] as String),
        category: m['category'] as String?,
        amount: _d(m['amount']),
        note: m['note'] as String?,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'date': date.toIso8601String(),
        'category': category,
        'amount': amount,
        'note': note,
      };
}

class Report {
  final int count;
  final double sales, tax, discount, collected, cogs, gross, expenses, purchases;
  final double receivable, payable, stockCost, stockValue;
  final List<(String, double, double)> top;
  final List<(String, double)> expenseByCategory;

  const Report({
    required this.count,
    required this.sales,
    required this.tax,
    required this.discount,
    required this.collected,
    required this.cogs,
    required this.gross,
    required this.expenses,
    required this.purchases,
    required this.receivable,
    required this.payable,
    required this.stockCost,
    required this.stockValue,
    required this.top,
    required this.expenseByCategory,
  });

  double get net => gross - expenses;
}

/// A member of the workshop's staff: who takes cars in, who works on them
/// and who drives. Staff may earn a commission on the work they do.
class Staff {
  int? id;
  String name;
  String? phone;
  double commission;
  bool active;

  /// manager, advisor, technician, cashier, driver or other.
  String role;

  /// Monthly salary, shown in the staff report.
  double salary;

  /// Working days (DateTime.monday..sunday) and hours ('HH:mm').
  List<int> days;
  String from;
  String to;

  Staff({
    this.id,
    required this.name,
    this.phone,
    this.commission = 0,
    this.active = true,
    this.role = 'advisor',
    this.salary = 0,
    List<int>? days,
    this.from = '08:00',
    this.to = '22:00',
  }) : days = days ?? const [1, 2, 3, 4, 6, 7];

  bool get isDriver => role == 'driver';
  bool get isTechnician => role == 'technician';

  static const roles = ['manager', 'advisor', 'technician', 'cashier', 'driver', 'other'];

  factory Staff.fromMap(Map<String, Object?> m) => Staff(
        id: m['id'] as int?,
        name: m['name'] as String,
        phone: m['phone'] as String?,
        commission: _d(m['commission']),
        active: (m['active'] as int? ?? 1) == 1,
        role: m['role'] as String? ?? 'advisor',
        salary: _d(m['salary']),
        days: [
          for (final p in ((m['days'] as String?) ?? '1,2,3,4,6,7').split(','))
            if (int.tryParse(p) != null) int.parse(p)
        ],
        from: m['hours_from'] as String? ?? '08:00',
        to: m['hours_to'] as String? ?? '22:00',
      );

  Map<String, Object?> toMap() => {
        'name': name,
        'phone': phone,
        'commission': commission,
        'active': active ? 1 : 0,
        'role': role,
        'salary': salary,
        'days': days.join(','),
        'hours_from': from,
        'hours_to': to,
      };
}

/// A booking: a car booked in for a service, collected from the customer's
/// address, or returned to it, and the job card it belongs to.
class Appointment {
  int? id;
  DateTime start;
  int minutes;
  int? partyId;
  String name;
  String? phone;
  String? email;

  /// Where to collect or return the car.
  String? address;
  int? staffId;
  String? staffName;

  /// The job card made from it (or returned by it).
  int? orderId;

  /// booked, confirmed, done, cancelled or no_show.
  String status;

  /// What the customer wants done.
  String? note;
  bool reminded;

  /// booking (the customer brings the car), pickup or delivery.
  String kind;

  /// The car, and its plate as written when it was booked.
  int? vehicleId;
  String? plate;

  Appointment({
    this.id,
    required this.start,
    this.minutes = 60,
    this.partyId,
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.staffId,
    this.staffName,
    this.orderId,
    this.status = 'booked',
    this.note,
    this.reminded = false,
    this.kind = 'booking',
    this.vehicleId,
    this.plate,
  });

  DateTime get end => start.add(Duration(minutes: minutes));

  /// Still to happen.
  bool get open => status == 'booked' || status == 'confirmed';

  /// A booking or a pickup brings a car in, so it starts a job card.
  bool get bringsCar => kind == 'booking' || kind == 'pickup';

  static const statuses = ['booked', 'confirmed', 'done', 'cancelled', 'no_show'];
  static const kinds = ['booking', 'pickup', 'delivery'];

  factory Appointment.fromMap(Map<String, Object?> m) => Appointment(
        id: m['id'] as int?,
        start: DateTime.parse(m['start'] as String),
        minutes: m['minutes'] as int? ?? 60,
        partyId: m['party_id'] as int?,
        name: m['name'] as String? ?? '',
        phone: m['phone'] as String?,
        email: m['email'] as String?,
        address: m['address'] as String?,
        staffId: m['staff_id'] as int?,
        staffName: m['staff_name'] as String?,
        orderId: m['order_id'] as int?,
        status: m['status'] as String? ?? 'booked',
        note: m['note'] as String?,
        reminded: (m['reminded'] as int? ?? 0) == 1,
        kind: m['kind'] as String? ?? 'booking',
        vehicleId: m['vehicle_id'] as int?,
        plate: m['plate'] as String?,
      );

  Map<String, Object?> toMap() => {
        'start': start.toIso8601String(),
        'minutes': minutes,
        'party_id': partyId,
        'name': name,
        'phone': phone,
        'email': email,
        'address': _s(address),
        'staff_id': staffId,
        'order_id': orderId,
        'status': status,
        'note': note,
        'reminded': reminded ? 1 : 0,
        'kind': kind,
        'vehicle_id': vehicleId,
        'plate': _s(plate),
      };
}

/// One staff member's work in a period: lines, net sales and commission.
class StaffCommission {
  final int staffId;
  final String name;
  final double services, net, commission;
  const StaffCommission(this.staffId, this.name, this.services, this.net, this.commission);
}

/// The counts on the job board and the home screen.
class BoardCounts {
  final int received, working, ready, out, late, bookingsToday, dueVehicles;
  final double revenueToday;
  const BoardCounts(
      this.received, this.working, this.ready, this.out, this.late, this.bookingsToday, this.dueVehicles, this.revenueToday);

  /// Cars being worked on in the workshop.
  int get inProcess => received + working;
}
