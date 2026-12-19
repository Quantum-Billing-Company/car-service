import 'package:flutter/material.dart';

import '../app_state.dart';
import '../car.dart';
import '../db.dart';
import '../models.dart';
import '../widgets.dart';
import 'scanner.dart';

/// An icon for an item on the price list, from its name and kind.
IconData productIcon(Product p) {
  final n = '${p.name} ${p.category ?? ''}'.toLowerCase();
  bool has(List<String> w) => w.any(n.contains);
  if (has(['battery', 'بطارية'])) return Icons.battery_charging_full_rounded;
  if (has(['tyre', 'tire', 'wheel', 'إطار', 'كفر', 'ترصيص'])) return Icons.tire_repair_rounded;
  if (has(['brake', 'فرامل', 'فحمات', 'هوب'])) return Icons.album_rounded;
  if (has(['ac ', 'a/c', 'air con', 'مكيف', 'تكييف', 'فريون'])) return Icons.ac_unit_rounded;
  if (has(['coolant', 'radiator', 'رديتر', 'تبريد'])) return Icons.thermostat_rounded;
  if (has(['filter', 'فلتر'])) return Icons.filter_alt_rounded;
  if (has(['oil', 'زيت', 'atf', 'fluid', 'سائل'])) return Icons.oil_barrel_rounded;
  if (has(['wash', 'polish', 'غسيل', 'تلميع', 'steam', 'بخار'])) return Icons.local_car_wash_rounded;
  if (has(['diagnos', 'inspect', 'check', 'فحص', 'كمبيوتر'])) return Icons.troubleshoot_rounded;
  if (has(['spark', 'plug', 'بوجي', 'بواجي', 'electric', 'كهرب'])) return Icons.electrical_services_rounded;
  if (has(['wiper', 'مساحات'])) return Icons.water_drop_rounded;
  if (has(['flush', 'فلاش', 'engine', 'محرك', 'injector', 'بخاخ', 'throttle'])) return Icons.engineering_rounded;
  if (p.trackStock) return Icons.settings_rounded;
  return Icons.build_rounded;
}

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key, this.lowOnly = false});
  final bool lowOnly;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _q = TextEditingController();
  List<Product> _items = [];
  List<String> _cats = [];
  String? _cat;
  late bool _low = widget.lowOnly;

  @override
  void initState() {
    super.initState();
    Db.productsChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Db.productsChanged.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final items = await Db.products(q: _q.text.trim(), category: _cat, lowOnly: _low);
    final cats = await Db.categories();
    if (mounted) {
      setState(() {
        _items = items;
        _cats = cats;
      });
    }
  }

  Future<void> _edit([Product? p]) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ProductForm(product: p)));
    if (saved == true) _load();
  }

  Future<void> _scan() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    final p = await Db.productByBarcode(code);
    if (!mounted) return;
    if (p != null) {
      _edit(p);
    } else {
      final saved = await Navigator.push<bool>(
          context, MaterialPageRoute(builder: (_) => ProductForm(product: Product(name: '', barcode: code))));
      if (saved == true) _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: BrandBar(
        title: Text(tr(_low ? 'low_stock' : 'products')),
        actions: [
          IconButton(
            tooltip: tr('low_stock'),
            icon: Icon(_low ? Icons.warning_amber_rounded : Icons.warning_amber_rounded),
            onPressed: () {
              setState(() => _low = !_low);
              _load();
            },
          ),
          if (hasCameraScan)
            IconButton(tooltip: tr('scan'), icon: const Icon(Icons.qr_code_scanner_rounded), onPressed: _scan),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(), child: const Icon(Icons.add_rounded)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _q,
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: tr('search_or_scan')),
            onChanged: (_) => _load(),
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
              ? const Empty(icon: Icons.inventory_2_rounded)
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 80),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final p = _items[i];
                    return ListTile(
                      onTap: () => _edit(p),
                      leading: CircleAvatar(child: Icon(productIcon(p), size: 20)),
                      title: Text(p.name),
                      subtitle: Text([
                        if ((p.category ?? '').isNotEmpty) p.category!,
                        if (p.hasClassPrices)
                          for (final c in vehicleClasses.skip(1))
                            if (p.priceOf(c) != p.price) '${className(c)} ${app.money(p.priceOf(c))}',
                        if (p.intervalKm > 0) '↻ ${app.km(p.intervalKm)}',
                        if (p.intervalMonths > 0) '↻ ${p.intervalMonths} ${tr('interval_months')}',
                        if ((p.barcode ?? '').isNotEmpty) p.barcode!,
                      ].join(' • ')),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(app.money(p.price), style: const TextStyle(fontWeight: FontWeight.bold)),
                          if (p.trackStock)
                            Text('${tr('stock')}: ${app.number(p.stock)} ${p.unit ?? ''}',
                                style: TextStyle(color: p.isLow ? Colors.orange.shade800 : cs.outline, fontSize: 12)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class ProductForm extends StatefulWidget {
  const ProductForm({super.key, this.product});
  final Product? product;

  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  final _form = GlobalKey<FormState>();
  late final Product p = widget.product ?? Product(name: '');
  late final _name = TextEditingController(text: p.name);
  late final _barcode = TextEditingController(text: p.barcode ?? '');
  late final _cat = TextEditingController(text: p.category ?? '');
  late final _price = TextEditingController(text: numText(p.price));
  late final _suv = TextEditingController(text: numText(p.priceSuv));
  late final _pickup = TextEditingController(text: numText(p.pricePickup));
  late final _truck = TextEditingController(text: numText(p.priceTruck));
  late final _km = TextEditingController(text: numText(p.intervalKm));
  late final _months = TextEditingController(text: numText(p.intervalMonths));
  late final _cost = TextEditingController(text: numText(p.cost));
  late final _stock = TextEditingController(text: numText(p.stock));
  late final _unit = TextEditingController(text: p.unit ?? '');
  late final _low = TextEditingController(text: numText(p.lowStock));
  late bool _track = p.trackStock;
  List<String> _cats = [];

  @override
  void initState() {
    super.initState();
    Db.categories().then((c) => mounted ? setState(() => _cats = c) : null);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    p
      ..name = _name.text.trim()
      ..barcode = _barcode.text.trim()
      ..category = _cat.text.trim()
      ..price = parseNum(_price.text) ?? 0
      ..priceSuv = _track ? 0 : parseNum(_suv.text) ?? 0
      ..pricePickup = _track ? 0 : parseNum(_pickup.text) ?? 0
      ..priceTruck = _track ? 0 : parseNum(_truck.text) ?? 0
      ..intervalKm = _track ? 0 : (parseNum(_km.text) ?? 0).clamp(0, double.infinity).toDouble()
      ..intervalMonths = _track ? 0 : (parseNum(_months.text) ?? 0).round().clamp(0, 120)
      ..cost = parseNum(_cost.text) ?? 0
      ..stock = parseNum(_stock.text) ?? 0
      ..unit = _unit.text.trim()
      ..lowStock = parseNum(_low.text) ?? 0
      ..trackStock = _track;
    if (p.barcode!.isNotEmpty) {
      final other = await Db.productByBarcode(p.barcode!);
      if (other != null && other.id != p.id) {
        if (mounted) toast(context, '${tr('barcode')}: ${other.name}');
        return;
      }
    }
    await Db.saveProduct(p);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (!await confirm(context, tr('confirm_delete'))) return;
    await Db.deleteProduct(p.id!);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12, width: 12);
    return Scaffold(
      appBar: BrandBar(
        title: Text(tr(p.id == null ? 'add_product' : 'edit_product')),
        actions: [if (p.id != null) IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: _delete)],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _name,
            autofocus: p.id == null,
            decoration: InputDecoration(labelText: tr('name')),
            validator: (v) => (v ?? '').trim().isEmpty ? tr('required') : null,
          ),
          gap,
          TextFormField(
            controller: _barcode,
            decoration: InputDecoration(
              labelText: tr('barcode'),
              suffixIcon: !hasCameraScan
                  ? null
                  : IconButton(
                icon: const Icon(Icons.qr_code_scanner_rounded),
                onPressed: () async {
                  final c = await scanBarcode(context);
                  if (c != null) _barcode.text = c;
                },
              ),
            ),
          ),
          gap,
          Autocomplete<String>(
            initialValue: TextEditingValue(text: _cat.text),
            optionsBuilder: (v) => _cats.where((c) => c.contains(v.text)),
            onSelected: (v) => _cat.text = v,
            fieldViewBuilder: (context, ctl, focus, onSubmit) => TextFormField(
              controller: ctl,
              focusNode: focus,
              decoration: InputDecoration(labelText: tr('category')),
              onChanged: (v) => _cat.text = v,
            ),
          ),
          gap,
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.inventory_2_rounded),
            title: Text(tr('is_part')),
            subtitle: Text(tr('part_hint')),
            value: _track,
            onChanged: (v) => setState(() => _track = v),
          ),
          if (!_track) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(tr('prices_per_class'),
                  style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
            ),
            Row(children: [
              Expanded(child: NumField(controller: _price, label: tr('vc_car'), required: true)),
              gap,
              Expanded(child: NumField(controller: _suv, label: tr('vc_suv'))),
            ]),
            gap,
            Row(children: [
              Expanded(child: NumField(controller: _pickup, label: tr('vc_pickup'))),
              gap,
              Expanded(child: NumField(controller: _truck, label: tr('vc_truck'))),
            ]),
            gap,
            NumField(controller: _cost, label: tr('cost')),
            gap,
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(tr('interval'),
                  style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
            ),
            Row(children: [
              Expanded(child: NumField(controller: _km, label: '${tr('interval_km')} (${tr(app.distUnit)})')),
              gap,
              Expanded(child: NumField(controller: _months, label: tr('interval_months'))),
            ]),
          ] else
            Row(children: [
              Expanded(child: NumField(controller: _price, label: tr('unit_price'), required: true)),
              gap,
              Expanded(child: NumField(controller: _cost, label: tr('cost'))),
            ]),
          gap,
          if (_track) ...[
            Row(children: [
              Expanded(child: NumField(controller: _stock, label: tr('stock'))),
              gap,
              Expanded(child: TextFormField(controller: _unit, decoration: InputDecoration(labelText: tr('unit')))),
            ]),
            gap,
            NumField(controller: _low, label: tr('low_stock_alert')),
          ] else
            TextFormField(controller: _unit, decoration: InputDecoration(labelText: tr('unit'))),
          const SizedBox(height: 24),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.check_rounded), label: Text(tr('save'))),
        ]),
      ),
    );
  }
}
