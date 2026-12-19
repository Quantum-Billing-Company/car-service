import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../car.dart';
import '../db.dart';
import '../models.dart';
import '../plate.dart';
import '../send.dart';
import '../widgets.dart';
import 'appointments.dart';
import 'clients.dart';
import 'orders.dart';
import 'sell.dart';

/// A licence plate drawn like the real one: a Saudi plate with its Arabic
/// row over the Latin one and the KSA strip, any other plate in a frame.
class PlateView extends StatelessWidget {
  const PlateView(this.plate, {super.key, this.scale = 1});
  final String plate;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final sp = saudiPlates ? saudiPlate(plate) : null;
    const ink = Color(0xFF111111);
    final border = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(6 * scale),
      border: Border.all(color: ink, width: 1.6 * scale),
    );
    TextStyle st(double size) =>
        TextStyle(color: ink, fontSize: size * scale, fontWeight: FontWeight.w800, height: 1.15, fontFamily: 'Cairo');
    if (sp == null) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 4 * scale),
        decoration: border,
        child: Text(plate.isEmpty ? '-' : plate, style: st(15), textDirection: TextDirection.ltr),
      );
    }
    Widget cell(String text, {bool arabic = false}) => Padding(
          padding: EdgeInsets.symmetric(horizontal: 6 * scale),
          child: Text(text, style: st(arabic ? 14 : 13), textDirection: arabic ? TextDirection.rtl : TextDirection.ltr),
        );
    final divider = Container(width: 1.2 * scale, color: ink);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        decoration: border,
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            IntrinsicWidth(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              IntrinsicHeight(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  cell(sp.$4, arabic: true),
                  divider,
                  cell(sp.$3, arabic: true),
                ]),
              ),
              Container(height: 1.2 * scale, color: ink),
              IntrinsicHeight(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  cell(sp.$2),
                  divider,
                  cell(sp.$1),
                ]),
              ),
            ]),
            ),
            Container(
              width: 18 * scale,
              color: const Color(0xFF1B5E20),
              alignment: Alignment.center,
              child: RotatedBox(
                quarterTurns: 1,
                child: Text('KSA', style: TextStyle(color: Colors.white, fontSize: 8 * scale, fontWeight: FontWeight.bold)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A short line about a vehicle: make, model, year and colour.
String vehicleLine(Vehicle v) => [
      if (v.title.isNotEmpty) v.title,
      if ((v.color ?? '').isNotEmpty) v.color!,
      className(v.cls),
    ].join('  ·  ');

/// Chooses a vehicle: [owner]'s first, with search over all of them and a
/// button to add one. Returns null when dismissed.
Future<Vehicle?> pickVehicle(BuildContext context, {Party? owner}) => showModalBottomSheet<Vehicle>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FractionallySizedBox(heightFactor: 0.88, child: _VehiclePicker(owner: owner)),
    );

class _VehiclePicker extends StatefulWidget {
  const _VehiclePicker({this.owner});
  final Party? owner;

  @override
  State<_VehiclePicker> createState() => _VehiclePickerState();
}

class _VehiclePickerState extends State<_VehiclePicker> {
  final _q = TextEditingController();
  List<Vehicle> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final q = _q.text.trim();
    // The owner's vehicles until something is typed, then everyone's.
    final items = await Db.vehicles(q: q, partyId: q.isEmpty ? widget.owner?.id : null, limit: 200);
    if (mounted) setState(() => _items = items);
  }

  Future<void> _add() async {
    final q = _q.text.trim();
    final v = await Navigator.push<Vehicle>(
      context,
      MaterialPageRoute(
        builder: (_) => VehicleForm(
          vehicle: Vehicle(plate: q, partyId: widget.owner?.id, partyName: widget.owner?.name),
        ),
      ),
    );
    if (v != null && mounted) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _q,
              autofocus: widget.owner == null,
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: tr('search_vehicle')),
              onChanged: (_) => _load(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(tooltip: tr('new_vehicle'), icon: const Icon(Icons.add_rounded), onPressed: _add),
        ]),
      ),
      Expanded(
        child: _items.isEmpty
            ? Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.directions_car_rounded),
                  label: Text(tr('new_vehicle')),
                  onPressed: _add,
                ),
              )
            : ListView.separated(
                itemCount: _items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final v = _items[i];
                  return ListTile(
                    leading: PlateView(v.plate, scale: 0.8),
                    title: Text(v.title.isEmpty ? className(v.cls) : v.title),
                    subtitle: Text([
                      if (v.partyName != null && v.partyId != widget.owner?.id) v.partyName!,
                      if (v.odometer > 0) app.km(v.odometer),
                    ].join('  ·  ')),
                    onTap: () => Navigator.pop(context, v),
                  );
                },
              ),
      ),
    ]);
  }
}

/// All vehicles, or those due for their service, with search by plate.
class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key, this.due = false});
  final bool due;

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> with SingleTickerProviderStateMixin {
  late final _tc = TabController(length: 2, vsync: this, initialIndex: widget.due ? 1 : 0);
  final _q = TextEditingController();
  List<Vehicle>? _items;

  @override
  void initState() {
    super.initState();
    _tc.addListener(() {
      if (!_tc.indexIsChanging) _load();
    });
    _load();
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await Db.vehicles(q: _q.text.trim(), due: _tc.index == 1, dueDays: app.dueDays);
    if (mounted) setState(() => _items = items);
  }

  Future<void> _open(Vehicle v) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => VehicleScreen(id: v.id!)));
    _load();
  }

  Future<void> _remind(Vehicle v) async {
    if ((v.partyPhone ?? '').isEmpty) {
      toast(context, tr('no_phone'));
      return;
    }
    await whatsapp(v.partyPhone!, dueMessage(v));
    await Db.setReminded(v.id!);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    return Scaffold(
      appBar: BrandBar(
        title: Text(tr('vehicles')),
        bottom: TabBar(
          controller: _tc,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: [Tab(text: tr('all_vehicles')), Tab(text: tr('due_service'))],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final v = await Navigator.push<Vehicle>(
              context, MaterialPageRoute(builder: (_) => VehicleForm(vehicle: Vehicle(plate: ''))));
          if (v != null && context.mounted) await _open(v);
          _load();
        },
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('new_vehicle')),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _q,
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: tr('search_vehicle')),
            onChanged: (_) => _load(),
          ),
        ),
        Expanded(
          child: items == null
              ? const Center(child: CircularProgressIndicator())
              : items.isEmpty
                  ? Empty(icon: Icons.directions_car_rounded, message: tr('no_vehicles'))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 96),
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final v = items[i];
                        final due = v.isDue(now, 0);
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: () => _open(v),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Row(children: [
                                PlateView(v.plate, scale: 0.85),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(v.title.isEmpty ? className(v.cls) : v.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(
                                      [
                                        if (v.partyName != null) v.partyName!,
                                        if (v.odometer > 0) app.km(v.odometer),
                                      ].join('  ·  '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12, color: cs.outline),
                                    ),
                                    if (v.nextDate != null || v.nextKm > 0)
                                      Text(
                                        '${tr('next_service')}: ${[
                                          if (v.nextKm > 0) app.km(v.nextKm),
                                          if (v.nextDate != null) app.date(v.nextDate!),
                                        ].join('  ·  ')}',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: due ? cs.error : cs.outline,
                                            fontWeight: due ? FontWeight.bold : null),
                                      ),
                                    if (_tc.index == 1 && v.remindedForNext)
                                      Text(tr('reminded_on').replaceAll('{date}', app.date(v.reminded!)),
                                          style: TextStyle(fontSize: 11, color: Colors.green.shade700)),
                                  ]),
                                ),
                                if (_tc.index == 1)
                                  IconButton(
                                    tooltip: tr('send_due'),
                                    icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
                                    onPressed: () => _remind(v),
                                  ),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}

/// Add or edit a vehicle. Returns the saved vehicle.
class VehicleForm extends StatefulWidget {
  const VehicleForm({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  State<VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends State<VehicleForm> {
  final _form = GlobalKey<FormState>();
  late final v = widget.vehicle;
  late final _plate = TextEditingController(text: v.plate);
  late final _make = TextEditingController(text: v.make ?? '');
  late final _model = TextEditingController(text: v.model ?? '');
  late final _year = TextEditingController(text: v.year == null ? '' : '${v.year}');
  late final _color = TextEditingController(text: v.color ?? '');
  late final _vin = TextEditingController(text: v.vin ?? '');
  late final _odo = TextEditingController(text: numText(v.odometer));
  late final _oil = TextEditingController(text: v.oil ?? '');
  late final _note = TextEditingController(text: v.note ?? '');
  late final _nextKm = TextEditingController(text: numText(v.nextKm));
  late String _cls = v.cls;
  late String _fuel = v.fuel;
  late DateTime? _nextDate = v.nextDate;
  late int? _partyId = v.partyId;
  late String? _partyName = v.partyName;
  bool _saving = false;

  static const makes = [
    'Toyota', 'Hyundai', 'Nissan', 'Kia', 'Ford', 'Chevrolet', 'GMC', 'Honda', 'Mazda', 'Mitsubishi', 'Lexus',
    'Mercedes-Benz', 'BMW', 'Audi', 'Volkswagen', 'Isuzu', 'Suzuki', 'Changan', 'Geely', 'MG', 'Chery', 'Haval',
    'Jeep', 'Dodge', 'Land Rover', 'Peugeot', 'Renault', 'Tesla',
  ];

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickOwner() async {
    final p = await pickClient(context);
    if (p != null && p.id != null) {
      setState(() {
        _partyId = p.id;
        _partyName = p.name;
      });
    }
  }

  Future<void> _pickNextDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: _nextDate ?? DateTime(now.year, now.month + app.nextMonthsDefault, now.day),
        firstDate: DateTime(now.year - 2),
        lastDate: DateTime(now.year + 6));
    if (d != null) setState(() => _nextDate = d);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _saving) return;
    final plate = cleanPlate(_plate.text);
    final other = await Db.vehicleByPlate(plate, except: v.id);
    if (!mounted) return;
    if (other != null) {
      if (await confirm(context, tr('plate_exists').replaceAll('{name}', other.partyName ?? '-'))) {
        if (mounted) Navigator.pop(context, other);
      }
      return;
    }
    setState(() => _saving = true);
    v
      ..plate = plate
      ..partyId = _partyId
      ..partyName = _partyName
      ..make = _opt(_make)
      ..model = _opt(_model)
      ..year = int.tryParse(_year.text.trim())
      ..color = _opt(_color)
      ..vin = _opt(_vin)?.toUpperCase()
      ..cls = _cls
      ..fuel = _fuel
      ..odometer = (parseNum(_odo.text) ?? 0).clamp(0, double.infinity).toDouble()
      ..oil = _opt(_oil)
      ..nextKm = (parseNum(_nextKm.text) ?? 0).clamp(0, double.infinity).toDouble()
      ..nextDate = _nextDate
      ..note = _opt(_note);
    await Db.saveVehicle(v);
    if (mounted) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12, width: 12);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: BrandBar(
        title: Text(tr(v.id == null ? 'new_vehicle' : 'edit_vehicle')),
        actions: [IconButton(onPressed: _saving ? null : _save, icon: const Icon(Icons.check_rounded))],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _plate,
            autofocus: v.id == null && v.plate.isEmpty,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
                labelText: tr('plate'), hintText: tr('plate_hint'), prefixIcon: const Icon(Icons.pin_rounded)),
            validator: (x) => cleanPlate(x ?? '').isEmpty ? tr('required') : null,
            onChanged: (_) => setState(() {}),
          ),
          if (_plate.text.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Center(child: PlateView(cleanPlate(_plate.text), scale: 1.3)),
            ),
          gap,
          Card(
            color: _partyId == null ? cs.secondaryContainer : null,
            child: ListTile(
              leading: const Icon(Icons.person_rounded),
              title: Text(_partyName ?? tr('choose_client')),
              subtitle: Text(tr('owner')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _pickOwner,
            ),
          ),
          gap,
          Row(children: [
            Expanded(
              child: Autocomplete<String>(
                initialValue: TextEditingValue(text: _make.text),
                optionsBuilder: (t) => t.text.isEmpty
                    ? const Iterable<String>.empty()
                    : makes.where((m) => m.toLowerCase().startsWith(t.text.toLowerCase())),
                onSelected: (x) => _make.text = x,
                fieldViewBuilder: (context, ctl, focus, _) => TextFormField(
                  controller: ctl,
                  focusNode: focus,
                  decoration: InputDecoration(labelText: tr('make')),
                  onChanged: (x) => _make.text = x,
                ),
              ),
            ),
            gap,
            Expanded(child: TextFormField(controller: _model, decoration: InputDecoration(labelText: tr('model')))),
          ]),
          gap,
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _year,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('year')),
                validator: (x) {
                  final t = (x ?? '').trim();
                  if (t.isEmpty) return null;
                  final y = int.tryParse(t);
                  return y == null || y < 1900 || y > DateTime.now().year + 1 ? tr('invalid') : null;
                },
              ),
            ),
            gap,
            Expanded(child: TextFormField(controller: _color, decoration: InputDecoration(labelText: tr('color')))),
          ]),
          gap,
          Text(tr('vehicle_class'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in vehicleClasses)
              ChoiceChip(label: Text(className(c)), selected: _cls == c, onSelected: (_) => setState(() => _cls = c)),
          ]),
          gap,
          Text(tr('fuel'), style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final f in fuelTypes)
              ChoiceChip(label: Text(tr('fuel_$f')), selected: _fuel == f, onSelected: (_) => setState(() => _fuel = f)),
          ]),
          gap,
          TextFormField(
            controller: _vin,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: tr('vin')),
          ),
          gap,
          Row(children: [
            Expanded(child: NumField(controller: _odo, label: '${tr('odometer')} (${tr(app.distUnit)})')),
            gap,
            Expanded(
              child: TextFormField(
                  controller: _oil, decoration: InputDecoration(labelText: tr('oil_type'), hintText: tr('oil_hint'))),
            ),
          ]),
          gap,
          Row(children: [
            Expanded(child: NumField(controller: _nextKm, label: '${tr('next_km')} (${tr(app.distUnit)})')),
            gap,
            Expanded(
              child: InkWell(
                onTap: _pickNextDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: tr('next_date'),
                    suffixIcon: _nextDate == null
                        ? const Icon(Icons.edit_calendar_rounded)
                        : IconButton(
                            icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _nextDate = null)),
                  ),
                  child: Text(_nextDate == null ? '-' : app.date(_nextDate!)),
                ),
              ),
            ),
          ]),
          gap,
          TextFormField(controller: _note, maxLines: 2, decoration: InputDecoration(labelText: tr('note'))),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
            icon: const Icon(Icons.check_rounded),
            label: Text(tr('save')),
          ),
        ]),
      ),
    );
  }
}

/// A vehicle's file: its details, next service and service history.
class VehicleScreen extends StatefulWidget {
  const VehicleScreen({super.key, required this.id});
  final int id;

  @override
  State<VehicleScreen> createState() => _VehicleScreenState();
}

class _VehicleScreenState extends State<VehicleScreen> {
  Vehicle? _v;
  List<Sale> _history = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Db.vehicle(widget.id);
    if (v == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final h = await Db.vehicleHistory(widget.id);
    if (mounted) {
      setState(() {
        _v = v;
        _history = h;
      });
    }
  }

  Future<void> _go(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  Future<void> _delete() async {
    if (!await confirm(context, tr('confirm_delete'))) return;
    await Db.deleteVehicle(widget.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    if (v == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final cs = Theme.of(context).colorScheme;
    final due = v.isDue(DateTime.now(), 0);
    Widget kv(IconData icon, String k, String val) =>
        ListTile(dense: true, leading: Icon(icon), title: Text(k), trailing: Text(val));
    return Scaffold(
      appBar: BrandBar(
        title: Text(v.title.isEmpty ? v.plate : v.title),
        actions: [
          IconButton(
              tooltip: tr('edit'), icon: const Icon(Icons.edit_rounded), onPressed: () => _go(VehicleForm(vehicle: v))),
          IconButton(tooltip: tr('delete'), icon: const Icon(Icons.delete_outline_rounded), onPressed: _delete),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _go(SellScreen(vehicle: v)),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('new_order')),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 96), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              PlateView(v.plate, scale: 1.4),
              const SizedBox(height: 8),
              Text(vehicleLine(v), textAlign: TextAlign.center),
              if ((v.vin ?? '').isNotEmpty)
                Text('${tr('vin')}: ${v.vin}', style: TextStyle(fontSize: 12, color: cs.outline)),
            ]),
          ),
        ),
        Card(
          color: due ? cs.errorContainer : null,
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.event_repeat_rounded),
              title: Text(tr('next_service')),
              subtitle: Text([
                if (v.nextKm > 0) app.km(v.nextKm),
                if (v.nextDate != null) app.date(v.nextDate!),
                if (v.nextKm <= 0 && v.nextDate == null) '-',
              ].join('  ·  ')),
              trailing: (v.partyPhone ?? '').isEmpty || (v.nextKm <= 0 && v.nextDate == null)
                  ? null
                  : IconButton(
                      tooltip: tr('send_due'),
                      icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
                      onPressed: () async {
                        await whatsapp(v.partyPhone!, dueMessage(v));
                        await Db.setReminded(v.id!);
                        _load();
                      },
                    ),
            ),
            if (v.remindedForNext)
              ListTile(
                dense: true,
                leading: Icon(Icons.done_rounded, color: Colors.green.shade700),
                title: Text(tr('reminded_on').replaceAll('{date}', app.date(v.reminded!))),
              ),
          ]),
        ),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.person_rounded),
              title: Text(v.partyName ?? '-'),
              subtitle: Text(tr('owner')),
              trailing: (v.partyPhone ?? '').isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('call'),
                      icon: const Icon(Icons.call_rounded),
                      onPressed: () => launchUrl(Uri(scheme: 'tel', path: v.partyPhone)),
                    ),
              onTap: v.partyId == null ? null : () => _go(ClientScreen(id: v.partyId!)),
            ),
            kv(Icons.speed_rounded, tr('odometer'), v.odometer > 0 ? app.km(v.odometer) : '-'),
            kv(Icons.local_gas_station_rounded, tr('fuel'), tr('fuel_${v.fuel}')),
            if ((v.oil ?? '').isNotEmpty) kv(Icons.oil_barrel_rounded, tr('oil_type'), v.oil!),
            if (v.lastVisit != null) kv(Icons.history_rounded, tr('last_visit'), app.date(v.lastVisit!)),
            if ((v.note ?? '').isNotEmpty) ListTile(dense: true, leading: const Icon(Icons.notes_rounded), title: Text(v.note!)),
          ]),
        ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ActionChip(
            avatar: const Icon(Icons.event_available_rounded, size: 18),
            label: Text(tr('book_service')),
            onPressed: () async {
              final owner = v.partyId == null ? null : await Db.party(v.partyId!);
              if (!context.mounted) return;
              await _go(AppointmentForm(day: DateTime.now(), client: owner, kind: 'booking', vehicle: v));
            },
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text('${tr('service_history')} (${_history.length})',
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
        ),
        if (_history.isEmpty) const Empty(icon: Icons.history_rounded),
        for (final s in _history)
          Card(
            child: ListTile(
              leading: Icon(statusIcons[s.status], color: statusColors[s.status]),
              title: Text('${app.date(s.date)}  ·  ${s.mileage > 0 ? app.km(s.mileage) : '-'}'),
              subtitle: Text([
                s.items.where((i) => i.kind != null).map((i) => i.name).join(', '),
                '#${s.ticket}  ·  ${app.money(s.total)}',
              ].where((x) => x.isNotEmpty).join('\n')),
              isThreeLine: s.items.isNotEmpty,
              onTap: () => _go(OrderScreen(id: s.id!)),
            ),
          ),
      ]),
    );
  }
}
