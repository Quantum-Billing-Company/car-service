import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:car_service/app_state.dart';
import 'package:car_service/db.dart';
import 'package:car_service/device.dart';
import 'package:car_service/models.dart';
import 'package:car_service/samples.dart';
import 'package:car_service/screens/appointments.dart';
import 'package:car_service/screens/clients.dart';
import 'package:car_service/screens/expenses.dart';
import 'package:car_service/screens/home.dart';
import 'package:car_service/screens/invoices.dart';
import 'package:car_service/screens/onboarding.dart';
import 'package:car_service/screens/orders.dart';
import 'package:car_service/screens/parties.dart';
import 'package:car_service/screens/products.dart';
import 'package:car_service/screens/purchases.dart';
import 'package:car_service/screens/reports.dart';
import 'package:car_service/screens/sell.dart';
import 'package:car_service/screens/server.dart';
import 'package:car_service/screens/settings.dart';
import 'package:car_service/screens/staff.dart';
import 'package:car_service/screens/vehicles.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens every main screen, in English and Arabic, on a phone and a wide
/// screen, with data in the database: a layout overflow or an exception
/// while building fails the test.
void main() {
  late Party client;
  late Staff driver;
  late int orderId, readyId;
  late Vehicle car;
  late Cart cart;

  setUpAll(() async {
    await initializeDateFormatting();
    PackageInfo.setMockInitialValues(
        appName: 'Quantum Car Service', packageName: 'car_service', version: '1.0.0', buildNumber: '1', buildSignature: '');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = Directory.systemTemp.createTempSync('screens');
    Db.overridePath = '${dir.path}/screens.db';
    Device.overrideDir = dir.path;
    await Device.load();
    await app.load();
    await app.set('lang', 'en');
    await app.set('store_name', 'Al Waha Auto Service Centre');
    await app.set('onboarded', '1');
    await app.set('sound', '0');
    await app.set('country', 'SA');
    await app.set('multi_staff', '1');
    await addSamplePriceList();
    final me = Staff(name: 'Huda Alharbi', role: 'manager', commission: 5);
    await Db.saveStaff(me);
    driver = Staff(name: 'Sami the driver', role: 'driver');
    await Db.saveStaff(driver);
    await app.set('main_staff_id', '${me.id}');
    client = Party(
      kind: 'C',
      name: 'Al Noor Hotel and Serviced Apartments Company',
      phone: '0500000001',
      crNo: '1010101010',
      vatNo: '300000000000003',
      contact: 'Omar Abdullah Alqahtani',
      address: 'King Fahd Road, Riyadh',
      note: 'Genuine parts only, call before extra work',
      discountPct: 10,
    );
    await Db.saveParty(client);
    await Db.topUp(client.id!, 200, 20);
    await Db.saveParty(Party(kind: 'S', name: 'Gulf Auto Parts'));
    car = Vehicle(
        plate: 'ABJ 1234',
        partyId: client.id,
        make: 'Toyota',
        model: 'Land Cruiser GXR',
        year: 2023,
        color: 'Pearl white',
        vin: 'JTMHV05J804123456',
        cls: 'suv',
        odometer: 84250,
        oil: '5W-30 synthetic, 7 L',
        nextKm: 89250,
        nextDate: DateTime.now().subtract(const Duration(days: 2)));
    await Db.saveVehicle(car);
    await Db.saveVehicle(Vehicle(plate: 'Dubai A 12345', partyId: client.id, make: 'Nissan', model: 'Patrol', cls: 'suv'));
    final now = DateTime.now();
    Sale o({String status = 'received', bool express = false}) => Sale(
          date: now,
          partyId: client.id,
          staffId: me.id,
          subtotal: 120,
          tax: 15.65,
          total: 120,
          paid: 50,
          method: 'cash',
          status: status,
          express: express,
          delivery: true,
          address: 'King Fahd Road',
          bay: '3',
          dueAt: now.subtract(const Duration(hours: 1)),
          vehicleId: car.id,
          plate: car.plate,
          vehicleName: car.title,
          mileage: 84250,
          nextKm: 89250,
          nextDate: DateTime(now.year, now.month + 6, now.day),
          inspection: {'brakes': 'now', 'tyres': 'soon', 'battery': 'ok', 'engine_oil': 'ok'},
          note: 'Noise from the front left wheel when braking',
          items: [
            SaleItem(productId: 1, name: 'Oil change (labour)', qty: 1, price: 40, cost: 0, kind: 'labor'),
            SaleItem(productId: 24, name: 'Engine oil 5W-30 synthetic', qty: 7, price: 35, cost: 22, kind: 'part', note: '7 L'),
            SaleItem(name: 'Delivery charge', qty: 1, price: 24, cost: 0),
          ],
        );
    orderId = await Db.saveSale(o(express: true));
    readyId = await Db.saveSale(o(status: 'ready'));
    await Db.saveSale(o(status: 'working'));
    await Db.saveAppointment(Appointment(
        start: now, name: client.name, partyId: client.id, staffId: driver.id, kind: 'delivery', orderId: readyId, address: 'Olaya'));
    await Db.saveAppointment(Appointment(start: now.add(const Duration(hours: 2)), name: 'Mona', kind: 'pickup', address: 'Malqa'));
    await Db.saveAppointment(Appointment(
        start: now.add(const Duration(hours: 3)), name: client.name, partyId: client.id, vehicleId: car.id, plate: car.plate));
    await Db.savePurchase(
        Purchase(date: now, total: 300, paid: 300, items: [PurchaseItem(name: 'Engine oil 5W-30 (20 L)', qty: 4, cost: 75)]),
        updateCost: false);
    await Db.saveExpense(Expense(date: now, category: 'Electricity', amount: 900));
    await app.set('tax_mode', 'inclusive');
    await app.set('tax_rate', '15');
    cart = Cart();
    cart.setCustomer(client);
    cart.setVehicle(car);
    cart.add(Product(id: 1, name: 'Oil change (labour)', price: 30, priceSuv: 40, intervalKm: 5000), qty: 1);
    cart.add(Product(id: 24, name: 'Engine oil 5W-30', price: 35, trackStock: true, stock: 40), qty: 7);
  });

  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'onboarding': () => const OnboardingScreen(),
    'new order': () => SellScreen(customer: client),
    'checkout': () => CheckoutScreen(cart: cart),
    'orders': () => const OrdersScreen(),
    'ready orders': () => const OrdersScreen(tab: 1),
    'order': () => OrderScreen(id: orderId),
    'ready order': () => OrderScreen(id: readyId),
    'just taken': () => OrderScreen(id: orderId, justSold: true, change: 5),
    'invoices': () => const InvoicesScreen(),
    'clients': () => const ClientsScreen(),
    'client': () => ClientScreen(id: client.id!),
    'client form': () => ClientForm(client: client),
    'price list': () => const ProductsScreen(),
    'product form': () => ProductForm(product: Product(name: 'Oil change', price: 30, priceSuv: 40, intervalKm: 5000)),
    'part form': () => ProductForm(product: Product(name: 'Oil filter', price: 30, trackStock: true, stock: 10)),
    'schedule': () => const AppointmentsScreen(),
    'trip form': () => AppointmentForm(day: DateTime.now(), client: client, kind: 'delivery', orderId: orderId),
    'booking form': () => AppointmentForm(day: DateTime.now(), client: client, kind: 'booking', vehicle: car),
    'vehicles': () => const VehiclesScreen(),
    'vehicles due': () => const VehiclesScreen(due: true),
    'vehicle': () => VehicleScreen(id: car.id!),
    'vehicle form': () => VehicleForm(vehicle: car),
    'new vehicle form': () => VehicleForm(vehicle: Vehicle(plate: '')),
    'new job card for the car': () => SellScreen(vehicle: car),
    'purchase form': () => const PurchaseForm(),
    'expenses': () => const ExpensesScreen(),
    'staff': () => const StaffScreen(),
    'staff form': () => StaffForm(staff: driver),
    'suppliers': () => const PartiesScreen(kind: 'S'),
    'reports': () => const ReportsScreen(),
    'settings': () => const SettingsScreen(),
    'shop server': () => const ServerScreen(),
  };

  for (final lang in ['en', 'ar']) {
    for (final size in [const Size(400, 860), const Size(1280, 860)]) {
      for (final e in screens.entries) {
        testWidgets('${e.key} • $lang • ${size.width.toInt()}', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.runAsync(() async {
            await app.set('lang', lang);
            await tester.pumpWidget(MaterialApp(
              locale: Locale(lang),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: e.value(),
            ));
            // Let the screen's database reads finish.
            for (var i = 0; i < 6; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 60));
              await tester.pump();
            }
          });
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byType(Scaffold), findsWidgets);
        });
      }
    }
  }

  Future<void> openTabs(WidgetTester tester, Widget screen, int tabs) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await app.set('lang', 'en');
      await tester.pumpWidget(MaterialApp(home: screen));
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump();
      }
    });
    expect(find.byType(Tab), findsNWidgets(tabs));
    for (var tab = 1; tab < tabs; tab++) {
      await tester.ensureVisible(find.byType(Tab).at(tab));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byType(Tab).at(tab));
        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 60));
          await tester.pump();
        }
      });
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'tab $tab');
    }
  }

  testWidgets('the customer opens each tab', (tester) => openTabs(tester, ClientScreen(id: client.id!), 4));
  testWidgets('the vehicles open each tab', (tester) => openTabs(tester, const VehiclesScreen(), 2));
  testWidgets('the orders board opens each tab', (tester) => openTabs(tester, const OrdersScreen(), 4));

  test('every string has English and Arabic', () {
    for (final k in ['os_received', 'vc_suv', 'server', 'top_up', 'ready_msg', 'pt_brakes', 'due_msg']) {
      expect(app.tIn('en', k), isNot(k));
      expect(app.tIn('ar', k), isNot(app.tIn('en', k)));
    }
  });
}
