# Quantum Car Service: free offline car service and workshop POS

A point of sale and job card app for car service centres and workshops on Android and Windows: oil changes, engine flush, coolant and radiator water, brakes, tyres, AC, washing and every other service. It runs fully offline: job cards, customers, vehicles and the price list stay in a database on the phone, tablet or PC, and one Windows PC can serve the workshop's other devices on the local network.

**Website:** [docs/](docs/index.html), for https://quantum-billing-company.github.io/car-service/ · [Privacy policy](docs/privacy.html)

**Languages:** English and العربية (right-to-left), for the screens and for every printout.

## Features

- **Vehicles**
  - Each car has its plate, make, model, year, colour, VIN, class (car, SUV, pickup, truck), fuel, odometer and oil type, and belongs to a customer.
  - Saudi plates are typed in Arabic or Latin letters, in any order, and shown as a real plate. Search finds a car by its plate either way.
  - Full service history per car, with the odometer at every visit.
- **Job cards**
  - A job number and a barcode for every car, with the odometer reading on arrival, the complaint, the bay, the technician and the promised ready time.
  - Status from received to in the workshop, ready, out for delivery and delivered. Late and express jobs come first, and ready cars show how long they have waited.
  - A check-in inspection (lights, tyres, brakes, fluids, battery, body and more) marked OK, check soon or needs repair.
  - Labour and parts on the same card, with parts taken from stock.
  - Scan the job card or type the plate at the counter to find a car, take what is still due and hand it over in one step.
- **Next service:** each service can set the next visit by kilometres and months (an oil change at +5,000 km or 6 months, for example). The next reading and date go on the receipt and the service sticker, and the Due tab lists cars to remind on WhatsApp.
- **Price list:** each service has a price per vehicle class, plus parts with part numbers and stock. A sample price list of oil and fluids, engine, brakes and tyres, electrical and AC, washing and inspection services is added on the first start, in Arabic or English.
- **Printing**
  - 80 mm or 58 mm thermal receipts with the logo, the job's barcode, the plate, the odometer and what is due, in one to three copies.
  - A service sticker for the windscreen with the next service reading and date.
  - An A4 job card with the vehicle, the inspection and signature lines, A4 tax invoices and customer statements.
  - Direct printing to a network receipt printer (ESC/POS on port 9100), with a test print and the cash drawer.
- **Bookings, pickup and delivery:** service bookings by time and technician, a job card started straight from a booking, car pickup and delivery by driver with the address on the map, and confirmations and reminders by WhatsApp or email.
- **Customers**
  - Found by phone or plate, with a duplicate check. Their cars, job cards and bookings on one screen, and business details (CR and VAT number, checked) for fleets and companies.
  - Prepaid credit with a bonus on top-ups, jobs paid from it, payments on account and a statement.
  - WhatsApp messages when a car is received or ready, and service reminders, in the workshop's own words.
- **Workshop server for several devices**
  - Turn on the server on the Windows PC in Settings › Workshop server. It shows its addresses, a pairing code and a QR code.
  - Counter PCs, tablets and technicians' phones on the same network connect by scanning the code, finding the server on the network or typing its address. They then read and write the PC's database, so every device sees the same job cards.
  - ZATCA signing and reporting run on the server for every device.
- **Staff:** managers, service advisors, technicians, cashiers and drivers with working hours, salary and commission. With one person, nothing asks for staff.
- **Saudi Arabia (ZATCA)**
  - Tax invoices with the QR code.
  - Phase 2 (Fatoora): connect the device with an OTP, each invoice is signed and reported, and voiding a signed invoice issues a credit note, as in Quantum POS.
- **Reports** with PDF export: job cards, services and parts, vehicles serviced, bookings, staff, customers, sales, product profit, tax, expenses, purchases, receivables, payables and parts stock.
- **Parts, purchases and expenses** with workshop expense categories, and suppliers.
- **Backup and restore** of the whole database to a single file.

## Windows

- **Install:** `quantum-car-service-setup.exe` installs for the current user, with no admin prompt.
- **Data:** the database is in `%APPDATA%\QuantumCarService`, never in the program folder. Upgrades keep it, and uninstalling asks before it deletes it.
- **Updates:** the app checks the latest GitHub release and offers the new version.
- **Workshop server:** listens on port 8787 (changeable) and answers discovery on UDP 8788. Windows may ask to allow it through the firewall the first time.
- `QUANTUM_CAR_DB` set to a file path makes the app use that database file instead.

## License

[PolyForm Shield 1.0.0](LICENSE), Copyright (c) 2026 Quantum Billing, LLC.

Bundled fonts are under the SIL Open Font License: [Cairo](assets/fonts/Cairo-OFL.txt) for body text and [Lalezar](assets/fonts/Lalezar-OFL.txt) for Arabic headings.

You can use the app for free, including to run a workshop or business. You may not sell it, or use its code to provide a product that competes with it.

Need branches, accounting or more users? See [Quantum Billing](https://www.quantum-billing.com/en), from the same team.

## Building

No local Flutter install is needed. The GitHub Actions workflows handle it:

- [`.github/workflows/android.yml`](.github/workflows/android.yml) runs `flutter create`, builds the APK and AAB and uploads them as artifacts. A `v*` tag publishes to Google Play when the Play key is set.
- [`.github/workflows/windows.yml`](.github/workflows/windows.yml) builds the Windows app, the zip and the Inno Setup installer ([`installer/quantum-car-service.iss`](installer/quantum-car-service.iss)), then checks that an upgrade and an uninstall keep the data.
- [`.github/workflows/zatca.yml`](.github/workflows/zatca.yml) runs the tests, including a live onboarding and reporting with ZATCA's developer portal.
- [`.github/workflows/screenshots.yml`](.github/workflows/screenshots.yml) takes the store and website screenshots on an Android emulator, in English and Arabic.

To build locally instead (use `--platforms windows` for Windows):

```sh
flutter create --org com.quantumbilling --project-name car_service --platforms android .
flutter pub get
flutter run
```
