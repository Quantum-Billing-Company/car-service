import 'package:flutter/material.dart';

import '../app_state.dart';
import '../car.dart';
import '../db.dart';
import '../models.dart';
import '../sound.dart';
import '../widgets.dart';
import '../zatca/service.dart';
import 'clients.dart';
import 'orders.dart';
import 'products.dart';
import 'scanner.dart';
import 'staff.dart';
import 'vehicles.dart';

/// A service or a part on the job card being written.
class CartLine {
  final Product product;
  double qty;
  double price;
  String? note;

  /// Who does this work (optional): their commission is counted on it.
  Staff? staff;
  CartLine(this.product, {String? cls, this.qty = 1, this.staff, this.note}) : price = product.priceOf(cls);
  double get total => qty * price;

  /// Labour (a service), as opposed to a part.
  bool get isLabor => !product.isPart;

  SaleItem toItem() => SaleItem(
        productId: product.id,
        name: product.name,
        qty: qty,
        price: price,
        cost: product.cost,
        kind: product.isPart ? 'part' : 'labor',
        note: note,
        staffId: staff?.id,
        commissionPct: staff?.commission ?? 0,
      );
}

class Cart extends ChangeNotifier {
  final lines = <CartLine>[];
  double discountValue = 0;
  bool discountPct = false;
  double servicePct = app.servicePct;
  Party? customer;

  /// The car, its class (which labour price applies) and today's odometer.
  Vehicle? vehicle;
  String cls = 'car';
  double mileage = 0;

  /// The next service; null = worked out from the services and the odometer.
  double? nextKm;
  DateTime? nextDate;

  /// Who takes the car in; given to lines as they are added (for commission).
  Staff? staff;

  /// Done first, at the express surcharge, and promised sooner.
  bool express = false;

  /// Returned to the customer's address, for the delivery charge.
  bool delivery = false;
  String address = '';
  double deliveryFee = app.deliveryFee;

  /// When the car is promised; null = worked out from express and the settings.
  DateTime? dueAt;
  String bay = '';

  /// Sets the customer, their address and their standing discount. A
  /// vehicle of someone else is let go.
  void setCustomer(Party? p) {
    customer = p;
    address = p?.address ?? '';
    if ((p?.discountPct ?? 0) > 0) {
      discountPct = true;
      discountValue = p!.discountPct;
    }
    if (vehicle != null && vehicle!.partyId != null && vehicle!.partyId != p?.id) vehicle = null;
    notifyListeners();
  }

  /// Sets the vehicle: its class prices the labour, and its owner is the customer.
  void setVehicle(Vehicle? v) {
    vehicle = v;
    if (v != null) {
      setClass(v.cls);
      if (mileage < v.odometer) mileage = 0;
    }
    notifyListeners();
  }

  /// Prices the labour on the card for vehicle class [c].
  void setClass(String c) {
    cls = c;
    for (final l in lines) {
      if (l.isLabor) l.price = l.product.priceOf(c);
    }
    notifyListeners();
  }

  /// Sets the staff member for every line, and for lines added later.
  void setStaff(Staff? st) {
    staff = st;
    for (final l in lines) {
      l.staff = st;
    }
    notifyListeners();
  }

  /// Services and parts, before the express and delivery charges.
  double get itemsTotal => r2(lines.fold(0.0, (a, l) => a + l.total));

  /// The labour, which express is charged on.
  double get laborTotal => r2(lines.where((l) => l.isLabor).fold(0.0, (a, l) => a + l.total));
  double get partsTotal => r2(itemsTotal - laborTotal);

  double get expressFee => express ? expressOf(laborTotal) : 0;
  double get deliveryCharge => delivery ? r2(deliveryFee) : 0;

  /// The discount as an amount, capped by the max-discount setting.
  double get discount {
    final a = discountPct ? itemsTotal * discountValue / 100 : discountValue;
    return r2(a.clamp(0, itemsTotal * app.maxDiscountPct / 100).toDouble());
  }

  /// Service charge: a percent of the job card after discount.
  double get service => r2((subtotal - discount).clamp(0, double.infinity) * servicePct / 100);

  /// When the car will be ready.
  DateTime get promised => dueAt ?? promisedAt(DateTime.now(), express: express);

  /// The next service, from the services' intervals unless set by hand.
  (double, DateTime?) get next {
    final auto = nextService(lines.where((l) => l.isLabor).map((l) => l.product), mileage, DateTime.now());
    return (nextKm ?? auto.$1, nextDate ?? auto.$2);
  }

  void add(Product p, {double qty = 1, bool scanned = false}) {
    if (scanned) {
      Sounds.scan();
    } else {
      Sounds.add();
    }
    // Lines typed in (no product) and lines with a note are never merged.
    final i = p.id == null
        ? -1
        : lines.indexWhere((l) => l.product.id == p.id && l.note == null && l.staff?.id == staff?.id);
    if (i >= 0) {
      lines[i].qty += qty;
    } else {
      lines.add(CartLine(p, cls: cls, qty: qty, staff: staff));
    }
    notifyListeners();
  }

  void setQty(CartLine l, double q) {
    if (q <= 0) {
      lines.remove(l);
    } else {
      l.qty = q;
    }
    notifyListeners();
  }

  void clear() {
    lines.clear();
    discountValue = 0;
    discountPct = false;
    servicePct = app.servicePct;
    customer = null;
    vehicle = null;
    cls = 'car';
    mileage = 0;
    nextKm = null;
    nextDate = null;
    staff = null;
    express = false;
    delivery = false;
    address = '';
    deliveryFee = app.deliveryFee;
    dueAt = null;
    bay = '';
    notifyListeners();
  }

  void changed() => notifyListeners();

  double get count => lines.fold(0.0, (a, l) => a + l.qty);

  /// Lines with the express and delivery charges.
  double get subtotal => r2(itemsTotal + expressFee + deliveryCharge);
  (double, double) get taxTotal => app.applyTax((subtotal - discount).clamp(0, double.infinity).toDouble() + service);
  double get tax => taxTotal.$1;
  double get total => taxTotal.$2;

  /// The job card's lines, with the express and delivery charges as lines
  /// of their own so receipts and e-invoices show them.
  List<SaleItem> items() => [
        for (final l in lines) l.toItem(),
        if (expressFee > 0) SaleItem(name: tr('express_fee'), qty: 1, price: expressFee, cost: 0),
        if (deliveryCharge > 0) SaleItem(name: tr('delivery_fee'), qty: 1, price: deliveryCharge, cost: 0),
      ];
}

class SellScreen extends StatefulWidget {
  const SellScreen({super.key, this.customer, this.pickup, this.vehicle});

  /// Filled in when the job card starts from a customer, a booking or a vehicle.
  final Party? customer;
  final Appointment? pickup;
  final Vehicle? vehicle;

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  final cart = Cart();
  final _q = TextEditingController();
  List<Product> _items = [];
  List<String> _cats = [];
  String? _cat;

  @override
  void initState() {
    super.initState();
    _start();
    _load();
  }

  Future<void> _start() async {
    var v = widget.vehicle;
    if (v == null && widget.pickup?.vehicleId != null) v = await Db.vehicle(widget.pickup!.vehicleId!);
    final partyId = widget.customer?.id ?? widget.pickup?.partyId ?? v?.partyId;
    final c = widget.customer ?? (partyId == null ? null : await Db.party(partyId));
    if (c != null && c.id != null) cart.setCustomer(c);
    if (v != null) cart.setVehicle(v);
    if ((widget.pickup?.address ?? '').isNotEmpty) cart.address = widget.pickup!.address!;
    if (widget.pickup?.kind == 'pickup') cart.delivery = true;
    cart.setStaff(await defaultStaff());
  }

  /// A line typed in: a repair or anything not on the list.
  Future<void> _addLine() async {
    final name = TextEditingController();
    final price = TextEditingController();
    final qty = TextEditingController(text: '1');
    var part = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(tr('add_line')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr('description'))),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, icon: const Icon(Icons.build_rounded), label: Text(tr('labor'))),
                ButtonSegment(value: true, icon: const Icon(Icons.settings_rounded), label: Text(tr('parts'))),
              ],
              selected: {part},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setD(() => part = v.first),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: NumField(controller: qty, label: tr('qty'))),
              const SizedBox(width: 8),
              Expanded(child: NumField(controller: price, label: tr('unit_price'))),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ok'))),
          ],
        ),
      ),
    );
    final q = parseNum(qty.text) ?? 1;
    if (ok != true || name.text.trim().isEmpty || q <= 0) return;
    // A typed part is counted as a part but does not touch stock (no product id).
    cart.add(Product(name: name.text.trim(), price: parseNum(price.text) ?? 0, trackStock: part), qty: q);
  }

  Future<void> _load() async {
    final items = await Db.products(q: _q.text.trim(), category: _cat);
    final cats = await Db.categories();
    if (mounted) {
      setState(() {
        _items = items;
        _cats = cats;
      });
    }
  }

  Future<void> _byCode(String code) async {
    final p = await Db.productByBarcode(code.trim());
    if (!mounted) return;
    if (p == null) {
      toast(context, tr('not_found'));
    } else {
      cart.add(p, scanned: true);
      _q.clear();
      _load();
    }
  }

  Future<void> _scan() async {
    final code = await scanBarcode(context);
    if (code != null) _byCode(code);
  }

  Future<void> _checkout() async {
    final done = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => CheckoutScreen(cart: cart, pickup: widget.pickup)));
    if (done == true) {
      if ((widget.pickup != null || widget.vehicle != null) && mounted) {
        Navigator.pop(context);
        return;
      }
      cart.clear();
      cart.setStaff(await defaultStaff());
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width > 800;
    final grid = Column(children: [
      _CustomerBar(cart: cart),
      ListenableBuilder(
        listenable: cart,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<String>(
              segments: [
                for (final c in vehicleClasses)
                  ButtonSegment(value: c, icon: Icon(classIcon(c), size: 18), label: Text(className(c))),
              ],
              selected: {cart.cls},
              showSelectedIcon: false,
              onSelectionChanged: (v) => cart.setClass(v.first),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: TextField(
          controller: _q,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: tr('search_or_scan'),
            suffixIcon: hasCameraScan
                ? IconButton(icon: const Icon(Icons.qr_code_scanner_rounded), onPressed: _scan)
                : null,
          ),
          onChanged: (_) => _load(),
          // Hardware (USB/Bluetooth) scanners type the code and press Enter.
          onSubmitted: _byCode,
        ),
      ),
      if (_cats.isNotEmpty)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            for (final c in [null, ..._cats])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(c ?? tr('all')),
                  selected: _cat == c,
                  onSelected: (_) {
                    setState(() => _cat = c);
                    _load();
                  },
                ),
              ),
          ]),
        ),
      Expanded(
        child: _items.isEmpty
            ? Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: Text(tr('add_product')),
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductForm()));
                    _load();
                  },
                ),
              )
            : ListenableBuilder(
                listenable: cart,
                builder: (context, _) => GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 150, childAspectRatio: 0.95, mainAxisSpacing: 6, crossAxisSpacing: 6),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final p = _items[i];
                    final price = p.priceOf(cart.cls);
                    final out = p.trackStock && p.stock <= 0;
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      color: out ? cs.errorContainer : null,
                      child: InkWell(
                        onTap: () => cart.add(p),
                        onLongPress: () => _askQty(p),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Icon(productIcon(p), color: p.isPart ? cs.tertiary : cs.primary, size: 30),
                            const SizedBox(height: 4),
                            Expanded(
                              child: Center(
                                child: Text(p.name,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                              ),
                            ),
                            Text(app.money(price),
                                textAlign: TextAlign.center,
                                style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
                            if (p.trackStock)
                              Text(app.number(p.stock),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 11, color: p.isLow ? Colors.orange.shade800 : cs.outline)),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    ]);

    return Scaffold(
      appBar: BrandBar(
        title: Text(tr('new_order')),
        actions: [
          IconButton(tooltip: tr('add_line'), icon: const Icon(Icons.playlist_add_rounded), onPressed: _addLine),
        ],
      ),
      body: wide
          ? Row(children: [
              Expanded(flex: 3, child: grid),
              const VerticalDivider(width: 1),
              Expanded(flex: 2, child: CartPanel(cart: cart, onCheckout: _checkout)),
            ])
          : grid,
      bottomNavigationBar: wide
          ? null
          : ListenableBuilder(
              listenable: cart,
              builder: (context, _) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: FilledButton(
                    onPressed: cart.lines.isEmpty ? null : _checkout,
                    style: FilledButton.styleFrom(padding: const EdgeInsets.all(14)),
                    child: Row(children: [
                      Badge(
                        label: Text(app.number(cart.count)),
                        isLabelVisible: cart.lines.isNotEmpty,
                        child: const Icon(Icons.car_repair_rounded),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: Text(tr('checkout'))),
                      Text(app.money(cart.total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ]),
                  ),
                ),
              ),
            ),
    );
  }

  Future<void> _askQty(Product p) async {
    final c = TextEditingController(text: '1');
    final q = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.name),
        content: NumField(controller: c, label: '${tr('qty')}${p.unit == null ? '' : ' (${p.unit})'}', autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, parseNum(c.text)), child: Text(tr('ok'))),
        ],
      ),
    );
    if (q == null || q <= 0) return;
    cart.add(p, qty: q);
  }
}

/// An icon for a vehicle class.
IconData classIcon(String c) => switch (c) {
      'suv' => Icons.airport_shuttle_rounded,
      'pickup' => Icons.local_shipping_outlined,
      'truck' => Icons.local_shipping_rounded,
      _ => Icons.directions_car_rounded,
    };

/// The customer and the car of the job card being written, with search and quick add.
class _CustomerBar extends StatelessWidget {
  const _CustomerBar({required this.cart});
  final Cart cart;

  Future<void> _pickVehicle(BuildContext context) async {
    final v = await pickVehicle(context, owner: cart.customer);
    if (v == null) return;
    // A vehicle with an owner brings its owner; one without gets this customer.
    if (v.partyId == null && cart.customer?.id != null) {
      v
        ..partyId = cart.customer!.id
        ..partyName = cart.customer!.name;
      await Db.saveVehicle(v);
    }
    if (v.partyId != null && v.partyId != cart.customer?.id) {
      final owner = await Db.party(v.partyId!);
      if (owner != null) cart.setCustomer(owner);
    }
    cart.setVehicle(v);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final c = cart.customer;
        final v = cart.vehicle;
        return Card(
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Column(children: [
            ListTile(
              tileColor: c == null ? cs.secondaryContainer : null,
              leading: CircleAvatar(child: Icon(c == null ? Icons.person_search_rounded : Icons.person_rounded)),
              title: Text(c?.name ?? tr('choose_client')),
              subtitle: c == null
                  ? Text(tr('quick_customer'))
                  : Text([
                      clientLine(c),
                      if (c.balance > 0.004) '${tr('balance_due')}: ${app.money(c.balance)}',
                      if (c.credit > 0.004) tr('wallet_left').replaceAll('{amount}', app.money(c.credit)),
                    ].where((x) => x.isNotEmpty).join('  ·  ')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                final p = await pickClient(context);
                if (p != null && p.id != null) {
                  cart.setCustomer(p);
                  // The customer's only car is chosen straight away.
                  if (cart.vehicle == null) {
                    final mine = await Db.vehicles(partyId: p.id);
                    if (mine.length == 1) cart.setVehicle(mine.first);
                  }
                }
              },
            ),
            const Divider(height: 1),
            ListTile(
              dense: true,
              leading: v == null ? const Icon(Icons.directions_car_rounded) : PlateView(v.plate, scale: 0.7),
              title: Text(v == null ? tr('choose_vehicle') : (v.title.isEmpty ? className(v.cls) : v.title)),
              subtitle: v == null ? null : Text(v.odometer > 0 ? '${tr('odometer')}: ${app.km(v.odometer)}' : className(v.cls)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _pickVehicle(context),
            ),
          ]),
        );
      },
    );
  }
}

/// The job card's lines with quantity steppers; used inline on tablets and in checkout.
class CartPanel extends StatelessWidget {
  const CartPanel({super.key, required this.cart, this.onCheckout});
  final Cart cart;
  final VoidCallback? onCheckout;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        if (cart.lines.isEmpty) {
          return Center(
              child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.car_repair_outlined, size: 56, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 8),
              Text(tr('cart_empty'),
                  textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
            ]),
          ));
        }
        return Column(children: [
          if (app.multiStaff)
            ListTile(
              dense: true,
              leading: const Icon(Icons.badge_rounded),
              title: Text(tr('taken_by')),
              subtitle: Text(cart.staff?.name ?? tr('no_staff')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                final st = await pickStaff(context);
                if (st != null) cart.setStaff(st.id == null ? null : st);
              },
            ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.build_rounded),
            title: Text('${tr('labor_total')}: ${app.money(cart.laborTotal)}  ·  ${tr('parts_total')}: ${app.money(cart.partsTotal)}'),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: cart.lines.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) => _LineTile(cart: cart, line: cart.lines[i]),
            ),
          ),
          if (onCheckout != null)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: FilledButton(
                  onPressed: onCheckout,
                  style: FilledButton.styleFrom(padding: const EdgeInsets.all(14)),
                  child: Row(children: [
                    Expanded(child: Text(tr('checkout'))),
                    Text(app.money(cart.total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
            ),
        ]);
      },
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({required this.cart, required this.line});
  final Cart cart;
  final CartLine line;

  /// Price, who did it and the note (part number, side, what was found).
  Future<void> _edit(BuildContext context) async {
    final price = TextEditingController(text: app.number(line.price));
    final note = TextEditingController(text: line.note ?? '');
    Staff? staff = line.staff;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(line.product.name),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            NumField(controller: price, label: tr('unit_price')),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              autofocus: true,
              decoration: InputDecoration(labelText: tr('item_note_short'), hintText: tr('item_note')),
            ),
            if (app.multiStaff) ...[
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.engineering_rounded),
                title: Text(tr('done_by')),
                subtitle: Text(staff?.name ?? tr('no_staff')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  final st = await pickStaff(ctx);
                  if (st != null) setD(() => staff = st.id == null ? null : st);
                },
              ),
            ],
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ok'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    line
      ..price = (parseNum(price.text) ?? line.price).clamp(0, double.infinity).toDouble()
      ..note = note.text.trim().isEmpty ? null : note.text.trim()
      ..staff = staff;
    cart.changed();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      leading: Icon(line.isLabor ? Icons.build_rounded : Icons.settings_rounded, color: line.isLabor ? cs.primary : cs.tertiary),
      title: Text(line.product.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text([
        '${app.money(line.price)} × ${app.number(line.qty)} = ${app.money(line.total)}',
        if (line.note != null) line.note!,
        if (app.multiStaff && line.staff != null) line.staff!.name,
      ].join('  ·  ')),
      onTap: () => _edit(context),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            icon: Icon(Icons.remove_circle_outline_rounded, color: cs.primary),
            onPressed: () => cart.setQty(line, line.qty - 1)),
        Text(app.number(line.qty), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        IconButton(
            icon: Icon(Icons.add_circle_outline_rounded, color: cs.primary),
            onPressed: () => cart.setQty(line, line.qty + 1)),
      ]),
    );
  }
}

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.cart, this.pickup});
  final Cart cart;

  /// The booking or pickup this job card came from: it is marked done and linked.
  final Appointment? pickup;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  Cart get cart => widget.cart;
  final _discount = TextEditingController();
  final _paid = TextEditingController();
  final _note = TextEditingController();
  final _service = TextEditingController();
  late final _address = TextEditingController(text: cart.address);
  late final _fee = TextEditingController(text: numText(cart.deliveryFee));
  late final _bay = TextEditingController(text: cart.bay);
  late final _mileage = TextEditingController(text: numText(cart.mileage));
  late final _nextKm = TextEditingController(text: numText(cart.next.$1));

  /// cash, card or transfer: paid now; credit: pay on collection; wallet: prepaid credit.
  String _method = 'credit';
  bool _saving = false;
  bool _pct = false;

  void _applyDiscount() {
    final v = parseNum(_discount.text) ?? 0;
    final amount = _pct ? cart.itemsTotal * v / 100 : v;
    if (amount > cart.itemsTotal * app.maxDiscountPct / 100 + 0.004) {
      toast(context, '${tr('max_discount')}: ${app.number(app.maxDiscountPct)}%');
    }
    cart.discountValue = v;
    cart.discountPct = _pct;
    cart.changed();
  }

  @override
  void initState() {
    super.initState();
    _discount.text = numText(cart.discountValue);
    _pct = cart.discountPct;
    _service.text = numText(cart.servicePct);
    if ((widget.pickup?.note ?? '').isNotEmpty) _note.text = widget.pickup!.note!;
    // A customer with prepaid credit pays from it by default.
    if ((cart.customer?.credit ?? 0) > 0.004) _method = 'wallet';
  }

  double get _paidValue {
    if (_method == 'credit') return parseNum(_paid.text) ?? 0;
    if (_method == 'wallet') {
      final credit = cart.customer?.credit ?? 0;
      return credit < cart.total ? credit : cart.total;
    }
    return parseNum(_paid.text) ?? cart.total;
  }

  Future<void> _pickCustomer() async {
    final p = await pickClient(context);
    if (p != null && p.id != null) {
      cart.setCustomer(p);
      _address.text = cart.address;
      _discount.text = numText(cart.discountValue);
      _pct = cart.discountPct;
      if (_method == 'wallet' && p.credit <= 0.004) _method = 'credit';
      setState(() {});
    }
  }

  Future<void> _pickVehicle() async {
    final v = await pickVehicle(context, owner: cart.customer);
    if (v == null) return;
    if (v.partyId == null && cart.customer?.id != null) {
      v
        ..partyId = cart.customer!.id
        ..partyName = cart.customer!.name;
      await Db.saveVehicle(v);
    }
    if (v.partyId != null && v.partyId != cart.customer?.id) {
      final owner = await Db.party(v.partyId!);
      if (owner != null) cart.setCustomer(owner);
    }
    cart.setVehicle(v);
    _syncNext();
  }

  /// The next-service field follows the odometer until it is typed in.
  void _syncNext() {
    if (cart.nextKm == null) _nextKm.text = numText(cart.next.$1);
    setState(() {});
  }

  Future<void> _pickDue() async {
    final cur = cart.promised;
    final d = await showDatePicker(
        context: context, initialDate: cur, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 120)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(cur));
    if (t == null) return;
    setState(() => cart.dueAt = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _pickNextDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: cart.next.$2 ?? DateTime(now.year, now.month + 6, now.day),
        firstDate: now,
        lastDate: DateTime(now.year + 6));
    if (d != null) setState(() => cart.nextDate = d);
  }

  Future<void> _finish() async {
    if (cart.lines.isEmpty || _saving) return;
    if (cart.customer == null) {
      toast(context, tr('customer_required'));
      return;
    }
    final hasLabor = cart.lines.any((l) => l.isLabor);
    if (hasLabor && cart.vehicle == null) {
      toast(context, tr('vehicle_required'));
      return;
    }
    if (cart.vehicle != null && cart.mileage <= 0) {
      toast(context, tr('mileage_required'));
      return;
    }
    if (cart.vehicle != null && cart.mileage < cart.vehicle!.odometer &&
        !await confirm(context, tr('mileage_lower').replaceAll('{km}', app.km(cart.vehicle!.odometer)))) {
      return;
    }
    if (!app.allowNegativeStock) {
      for (final l in cart.lines) {
        if (l.product.trackStock && l.product.id != null && l.qty > l.product.stock) {
          if (mounted) toast(context, '${tr('stock_short')} ${l.product.name}');
          return;
        }
      }
    }
    cart.address = _address.text.trim();
    cart.bay = _bay.text.trim();
    if (!mounted) return;
    setState(() => _saving = true);
    final total = cart.total;
    final paid = _paidValue;
    final v = cart.vehicle;
    final next = v == null ? (0.0, null) : cart.next;
    final sale = Sale(
      date: DateTime.now(),
      partyId: cart.customer?.id,
      subtotal: cart.subtotal,
      discount: cart.discount,
      service: cart.service,
      tax: cart.tax,
      total: total,
      // Change given back is not money received.
      paid: paid > total ? total : r2(paid),
      method: _method,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      items: cart.items(),
      staffId: cart.staff?.id,
      dueAt: cart.promised,
      express: cart.express,
      expressFee: cart.expressFee,
      delivery: cart.delivery,
      address: cart.delivery ? cart.address : null,
      deliveryFee: cart.deliveryCharge,
      bay: cart.bay,
      vehicleId: v?.id,
      plate: v?.plate,
      vehicleName: v == null || v.title.isEmpty ? null : v.title,
      mileage: v == null ? 0 : cart.mileage,
      nextKm: next.$1,
      nextDate: next.$2,
    );
    final int id;
    try {
      id = await Db.saveSale(sale);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, '$e');
      }
      return;
    }
    if (widget.pickup?.id != null) {
      await Db.setAppointment(widget.pickup!.id!, {'status': 'done', 'order_id': id});
    }
    // Saudi Phase 2: sign now so the receipt carries the signed QR code.
    if (app.zatcaPhase2) {
      try {
        final saved = await Db.sale(id);
        if (saved != null) await Zatca.sign(saved);
      } catch (e) {
        if (mounted) toast(context, 'ZATCA: $e');
      }
    }
    Db.ordersChanged.value++;
    if (!mounted) return;
    final change = paid > total && _method != 'credit' && _method != 'wallet' ? paid - total : 0.0;
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => OrderScreen(id: id, change: change, justSold: true)),
      result: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: BrandBar(
        title: Text(tr('checkout')),
        actions: [
          IconButton(
            tooltip: tr('clear_cart'),
            icon: const Icon(Icons.remove_shopping_cart_rounded),
            onPressed: () async {
              if (await confirm(context, tr('clear_cart'))) {
                cart.clear();
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final wallet = cart.customer?.credit ?? 0;
          final change = _paidValue - cart.total;
          final v = cart.vehicle;
          final next = cart.next;
          return ListView(padding: const EdgeInsets.all(12), children: [
            Card(
              child: SizedBox(height: (cart.lines.length * 64.0 + 56).clamp(120, 340).toDouble(), child: CartPanel(cart: cart)),
            ),
            const SizedBox(height: 8),
            Card(
              color: cart.customer == null ? cs.errorContainer : null,
              child: ListTile(
                leading: const Icon(Icons.person_rounded),
                title: Text(cart.customer?.name ?? tr('choose_client')),
                subtitle: cart.customer == null ? Text(tr('customer_required')) : Text(clientLine(cart.customer!)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _pickCustomer,
              ),
            ),
            Card(
              color: v == null && cart.lines.any((l) => l.isLabor) ? cs.errorContainer : null,
              child: Column(children: [
                ListTile(
                  leading: v == null ? const Icon(Icons.directions_car_rounded) : PlateView(v.plate, scale: 0.75),
                  title: Text(v == null ? tr('choose_vehicle') : (v.title.isEmpty ? className(v.cls) : v.title)),
                  subtitle: Text(v == null ? tr('vehicle_required') : vehicleLine(v)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _pickVehicle,
                ),
                if (v != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(children: [
                      NumField(
                        controller: _mileage,
                        label: '${tr('odometer')} (${tr(app.distUnit)})',
                        onChanged: (x) {
                          cart.mileage = (parseNum(x) ?? 0).clamp(0, double.infinity).toDouble();
                          _syncNext();
                        },
                      ),
                      if (v.odometer > 0)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('${tr('last_visit')}: ${app.km(v.odometer)}',
                                style: TextStyle(fontSize: 12, color: cs.outline)),
                          ),
                        ),
                      gap,
                      Row(children: [
                        Expanded(
                          child: NumField(
                            controller: _nextKm,
                            label: tr('next_km'),
                            onChanged: (x) {
                              cart.nextKm = parseNum(x) ?? 0;
                              cart.changed();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: _pickNextDate,
                            child: InputDecorator(
                              decoration: InputDecoration(
                                  labelText: tr('next_date'), suffixIcon: const Icon(Icons.edit_calendar_rounded)),
                              child: Text(next.$2 == null ? '-' : app.date(next.$2!)),
                            ),
                          ),
                        ),
                      ]),
                    ]),
                  ),
              ]),
            ),
            Card(
              child: Column(children: [
                SwitchListTile(
                  secondary: Icon(Icons.bolt_rounded, color: cart.express ? Colors.orange.shade800 : null),
                  title: Text(tr('express')),
                  subtitle: Text(tr('express_hint').replaceAll('{pct}', app.number(app.expressPct)) +
                      (cart.express ? '  ·  ${app.money(cart.expressFee)}' : '')),
                  value: cart.express,
                  onChanged: (v) {
                    cart.express = v;
                    cart.dueAt = null;
                    cart.changed();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.event_available_rounded),
                  title: Text(tr('due_at')),
                  subtitle: Text(app.dateTime(cart.promised)),
                  trailing: const Icon(Icons.edit_calendar_rounded),
                  onTap: _pickDue,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.local_shipping_rounded),
                  title: Text(tr(cart.delivery ? 'deliver_home' : 'collect_in_shop')),
                  value: cart.delivery,
                  onChanged: (v) {
                    cart.delivery = v;
                    cart.changed();
                  },
                ),
                if (cart.delivery)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _address,
                          decoration: InputDecoration(labelText: tr('address'), prefixIcon: const Icon(Icons.place_rounded)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: NumField(
                          controller: _fee,
                          label: tr('delivery_fee'),
                          onChanged: (v) {
                            cart.deliveryFee = (parseNum(v) ?? 0).clamp(0, double.infinity).toDouble();
                            cart.changed();
                          },
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
            gap,
            Row(children: [
              Expanded(
                child: NumField(
                  controller: _discount,
                  label: '${tr('discount')}${_pct ? ' %' : ''}',
                  onChanged: (_) => _applyDiscount(),
                ),
              ),
              const SizedBox(width: 8),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(app.currency)),
                  const ButtonSegment(value: true, label: Text('%')),
                ],
                selected: {_pct},
                showSelectedIcon: false,
                onSelectionChanged: (s) {
                  setState(() => _pct = s.first);
                  _applyDiscount();
                },
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _bay,
                  decoration: InputDecoration(labelText: tr('bay'), hintText: '3'),
                ),
              ),
            ]),
            gap,
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'credit', icon: const Icon(Icons.schedule_rounded), label: Text(tr('pay_on_collect'))),
                  for (final m in ['cash', 'card', 'transfer']) ButtonSegment(value: m, label: Text(tr(m))),
                  if (wallet > 0.004)
                    ButtonSegment(value: 'wallet', icon: const Icon(Icons.account_balance_wallet_rounded), label: Text(tr('wallet'))),
                ],
                selected: {_method},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() {
                  _method = s.first;
                  _paid.text = '';
                }),
              ),
            ),
            if (_method == 'wallet')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(tr('wallet_left').replaceAll('{amount}', app.money(wallet)), textAlign: TextAlign.center),
              ),
            if (_method != 'wallet') ...[
              gap,
              NumField(
                controller: _paid,
                label: '${tr('paid')}${_method == 'credit' ? '' : ' (${app.money(cart.total)})'}',
                onChanged: (_) => setState(() {}),
              ),
            ],
            gap,
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: InputDecoration(labelText: tr('complaint'), hintText: tr('complaint_hint')),
            ),
            gap,
            Card(
              color: cs.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  if (cart.laborTotal > 0) KV(tr('labor_total'), app.money(cart.laborTotal)),
                  if (cart.partsTotal > 0) KV(tr('parts_total'), app.money(cart.partsTotal)),
                  KV(tr('subtotal'), app.money(cart.itemsTotal)),
                  if (cart.expressFee > 0) KV(tr('express_fee'), app.money(cart.expressFee)),
                  if (cart.deliveryCharge > 0) KV(tr('delivery_fee'), app.money(cart.deliveryCharge)),
                  if (cart.discount > 0) KV(tr('discount'), '- ${app.money(cart.discount)}'),
                  if (cart.service > 0) KV('${tr('service')} ${app.number(cart.servicePct)}%', app.money(cart.service)),
                  if (app.taxMode != TaxMode.none) KV('${tr('tax')} ${app.number(app.taxRate)}%', app.money(cart.tax)),
                  const Divider(),
                  KV(tr('total'), app.money(cart.total), bold: true),
                  if (change > 0.004 && _method != 'credit')
                    KV(tr('change'), app.money(change), bold: true, color: Colors.green.shade800),
                  if (change < -0.004) KV(tr('due_on_collect'), app.money(-change), bold: true, color: cs.error),
                ]),
              ),
            ),
            gap,
            FilledButton.icon(
              onPressed: cart.lines.isEmpty || _saving ? null : _finish,
              style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: Text(tr('take_order'), style: const TextStyle(fontSize: 18)),
            ),
          ]);
        },
      ),
    );
  }
}
