// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get navHome => 'Home';

  @override
  String get navGarage => 'Garage';

  @override
  String get navTrips => 'Trips';

  @override
  String get navCosts => 'Costs';

  @override
  String get navProfile => 'Profile';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get add => 'Add';

  @override
  String get next => 'Next';

  @override
  String get retry => 'Try again';

  @override
  String get all => 'All';

  @override
  String get noValue => 'Not specified';

  @override
  String get deleteConfirmTitle => 'Delete this?';

  @override
  String get deleteConfirmBody => 'This cannot be undone.';

  @override
  String get errorGeneric => 'That didn\'t work. Please try again.';

  @override
  String get fieldRequired => 'Please fill this in';

  @override
  String get invalidNumber => 'Enter a valid number';

  @override
  String get today => 'Today';

  @override
  String get thisMonth => 'This month';

  @override
  String get thisYear => 'This year';

  @override
  String get date => 'Date';

  @override
  String get note => 'Note';

  @override
  String get removeDate => 'Clear date';

  @override
  String get onbTitle1 => 'Your car. All in view.';

  @override
  String get onbBody1 =>
      'Mileage, maintenance, inspection and costs for each of your vehicles, whatever the make.';

  @override
  String get onbTitle2 => 'An odometer that keeps up';

  @override
  String get onbBody2 =>
      'Enter your odometer once. Confirmed trips are added; buses, trains and other cars are not.';

  @override
  String get onbTitle3 => 'Your data stays yours';

  @override
  String get onbBody3 =>
      'AutoBuddy works without an account and offline. Routes are stored only if you allow it.';

  @override
  String get onbAcceptTerms =>
      'I accept the terms of use and have read the privacy notice.';

  @override
  String get onbStartGuest => 'Start without an account';

  @override
  String get onbSignIn => 'Sign in or register';

  @override
  String get termsOfUse => 'Terms of use';

  @override
  String get privacyPolicy => 'Privacy notice';

  @override
  String get signIn => 'Sign in';

  @override
  String get signUp => 'Register';

  @override
  String get signOut => 'Sign out';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get newPassword => 'New password';

  @override
  String get emailInvalid => 'Enter a valid email address';

  @override
  String get passwordTooShort => 'At least 8 characters';

  @override
  String get forgotPassword => 'Forgot your password?';

  @override
  String get resetSent =>
      'If an account exists for this address, we\'ve sent you a link.';

  @override
  String get sendResetLink => 'Send reset link';

  @override
  String get verifyEmail =>
      'Almost done: confirm your address using the link in the email, then sign in.';

  @override
  String get passwordChanged => 'Password changed';

  @override
  String get continueApple => 'Continue with Apple';

  @override
  String get continueGoogle => 'Continue with Google';

  @override
  String get authInvalid => 'Email or password is incorrect.';

  @override
  String get authNotConfirmed => 'Please confirm your email address first.';

  @override
  String get authRateLimited => 'Too many attempts. Please wait a moment.';

  @override
  String get noConnection =>
      'No connection. Your local data is still available.';

  @override
  String get cloudNotConfigured =>
      'Cloud accounts are not set up in this build. Your data stays on this device.';

  @override
  String get guestMode => 'Guest mode';

  @override
  String get guestModeBody => 'All data is only on this device.';

  @override
  String get signOutBody =>
      'Your data will be synced and then removed from this device.';

  @override
  String get signOutUnsynced =>
      'Sync failed. If you sign out anyway, unsaved changes will be lost.';

  @override
  String get signOutAnyway => 'Sign out anyway';

  @override
  String get addVehicle => 'Add vehicle';

  @override
  String get editVehicle => 'Edit vehicle';

  @override
  String get garageEmptyTitle => 'Your garage is empty';

  @override
  String get garageEmptyBody =>
      'Add your first vehicle. Make, model and odometer reading are enough.';

  @override
  String get activeVehicle => 'Selected';

  @override
  String get selectVehicle => 'Make active vehicle';

  @override
  String get make => 'Make';

  @override
  String get model => 'Model';

  @override
  String get modelYear => 'Model year';

  @override
  String get firstRegistration => 'First registration';

  @override
  String get plate => 'Licence plate';

  @override
  String get vin => 'VIN';

  @override
  String get vinInvalid => 'A VIN has 17 characters without I, O or Q';

  @override
  String get fuelType => 'Powertrain';

  @override
  String get engine => 'Engine';

  @override
  String get power => 'Power';

  @override
  String get powerKw => 'Power in kW';

  @override
  String get purchaseDate => 'Purchase date';

  @override
  String get purchasePrice => 'Purchase price';

  @override
  String get vehicleColor => 'Colour';

  @override
  String get vehiclePhoto => 'Vehicle photo';

  @override
  String get photoCamera => 'Take photo';

  @override
  String get photoGallery => 'Choose from gallery';

  @override
  String get photoRemove => 'Remove photo';

  @override
  String get sectionBasics => 'Basics';

  @override
  String get sectionTech => 'Technical';

  @override
  String get sectionPurchase => 'Purchase';

  @override
  String get deleteVehicleBody =>
      'Trips, maintenance, costs and documents of this vehicle will be deleted too.';

  @override
  String get fuelPetrol => 'Petrol';

  @override
  String get fuelDiesel => 'Diesel';

  @override
  String get fuelHybrid => 'Hybrid';

  @override
  String get fuelPhev => 'Plug-in hybrid';

  @override
  String get fuelElectric => 'Electric';

  @override
  String get fuelLpg => 'LPG';

  @override
  String get fuelCng => 'CNG';

  @override
  String get odometer => 'Odometer';

  @override
  String get odometerEstimated => 'Estimated';

  @override
  String get odometerConfirmed => 'Confirmed from odometer';

  @override
  String odometerSince(String distance, String date) {
    return '$distance since confirmed on $date';
  }

  @override
  String get correctOdometer => 'Enter odometer reading';

  @override
  String get correctOdometerBody =>
      'Read the value from your dashboard. From then on only new confirmed trips are added.';

  @override
  String odometerLower(String value) {
    return 'This is below the last confirmed reading ($value). Save anyway?';
  }

  @override
  String get odometerHistory => 'Correction history';

  @override
  String odometerDeviation(String value) {
    return 'Difference from estimate: $value';
  }

  @override
  String get sourceManual => 'Manual';

  @override
  String get sourceGps => 'GPS';

  @override
  String get sourceObd => 'OBD2';

  @override
  String get sourceManufacturer => 'Manufacturer';

  @override
  String get sourceOcr => 'Photo recognition';

  @override
  String get odometerLimits =>
      'Estimated means: last odometer reading plus confirmed trips. Trips made without your phone are missing.';

  @override
  String get lastTrip => 'Last trip';

  @override
  String get noTripYet => 'No trips yet';

  @override
  String get monthlyCosts => 'Costs this month';

  @override
  String get nextService => 'Next service';

  @override
  String get nextTuv => 'Inspection';

  @override
  String get notPlanned => 'Not scheduled';

  @override
  String get openTasks => 'Maintenance due';

  @override
  String get vehicleStatus => 'Vehicle status';

  @override
  String get statusOk => 'All good';

  @override
  String get statusSoon => 'Coming up';

  @override
  String get statusOverdue => 'Overdue';

  @override
  String get statusUnplanned => 'Interval missing';

  @override
  String get trackingStatus => 'Trip detection';

  @override
  String get trackingManual => 'Started manually';

  @override
  String get trackingRunning => 'Trip in progress';

  @override
  String get startTrip => 'Start trip';

  @override
  String pendingTripsBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trips awaiting confirmation',
      one: '1 trip awaiting confirmation',
    );
    return '$_temp0';
  }

  @override
  String get tripsEmptyTitle => 'No trips yet';

  @override
  String get tripsEmptyBody => 'Start a GPS recording or enter a trip by hand.';

  @override
  String get tripsNoMatch => 'No trips match this selection';

  @override
  String get addTrip => 'Enter trip';

  @override
  String get editTrip => 'Edit trip';

  @override
  String get distance => 'Distance';

  @override
  String get duration => 'Duration';

  @override
  String get avgSpeed => 'Avg. speed';

  @override
  String get startTime => 'Start';

  @override
  String get endTime => 'End';

  @override
  String get startPlace => 'From';

  @override
  String get endPlace => 'To';

  @override
  String get category => 'Category';

  @override
  String get vehicle => 'Vehicle';

  @override
  String get catPrivate => 'Private';

  @override
  String get catBusiness => 'Business';

  @override
  String get catCommute => 'Commute';

  @override
  String get catOther => 'Other';

  @override
  String get statusPending => 'Unconfirmed';

  @override
  String get statusConfirmed => 'Confirmed';

  @override
  String get statusRejected => 'Not counted';

  @override
  String pendingQuestion(String distance) {
    return 'We detected a trip of $distance. Were you driving your registered vehicle?';
  }

  @override
  String get answerMine => 'Yes, my vehicle';

  @override
  String get answerOther => 'Another vehicle';

  @override
  String get answerTransit => 'Bus or train';

  @override
  String get answerIgnore => 'Ignore trip';

  @override
  String get tripBeforeAnchor =>
      'This trip is before the last confirmed reading. It is already included and won\'t change the odometer.';

  @override
  String get tripOverlap => 'The vehicle already has a trip at this time.';

  @override
  String get tripEndBeforeStart => 'The end must be after the start.';

  @override
  String get tripInFuture => 'The trip can\'t be in the future.';

  @override
  String get tripTooFast => 'Distance and duration don\'t match.';

  @override
  String get logbookLegal =>
      'This logbook has not been verified for tax purposes.';

  @override
  String tripCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trips',
      one: '1 trip',
    );
    return '$_temp0';
  }

  @override
  String get recordingTitle => 'Record trip';

  @override
  String get recordingHint =>
      'AutoBuddy measures the distance by GPS, even with the screen locked. End the trip when you arrive; it ends by itself after 15 minutes of standstill.';

  @override
  String get recordingStart => 'Start recording';

  @override
  String get recordingStop => 'End trip';

  @override
  String get recordingWaiting => 'Waiting for GPS signal';

  @override
  String get recordingPaused => 'Vehicle stopped';

  @override
  String get recordingActive => 'Recording';

  @override
  String recordingSaved(String distance) {
    return 'Trip saved: $distance';
  }

  @override
  String get recordingTooShort => 'Distance too short, nothing saved.';

  @override
  String get recordingInterrupted =>
      'Location access ended. The distance so far is in your logbook as unconfirmed.';

  @override
  String get locationRationale =>
      'To measure distance AutoBuddy needs your location, only while a recording is running.';

  @override
  String get locationDenied =>
      'Location access denied. You can still enter trips by hand.';

  @override
  String get locationServiceOff => 'Location services are turned off.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get recordingNotifTitle => 'AutoBuddy is recording your trip';

  @override
  String get recordingNotifBody => 'Tap to view or end the trip.';

  @override
  String get autoDetectionInfo =>
      'Automatic background detection (Bluetooth, motion sensors) is still in development. Until then you start recordings yourself.';

  @override
  String get maintenance => 'Maintenance';

  @override
  String get addTask => 'Plan maintenance';

  @override
  String get editTask => 'Edit maintenance';

  @override
  String get maintenanceEmpty =>
      'No maintenance planned yet. Add an oil change, service or inspection and AutoBuddy will remind you in time.';

  @override
  String get taskType => 'Type';

  @override
  String get taskTitle => 'Title';

  @override
  String get intervalKm => 'Interval (distance)';

  @override
  String get intervalMonths => 'Interval in months';

  @override
  String get fixedDueDate => 'Fixed date';

  @override
  String get lastDoneDate => 'Last done on';

  @override
  String get lastDoneKm => 'Last done at';

  @override
  String get intervalHint =>
      'You\'ll find the right intervals in your vehicle\'s service book or manual. AutoBuddy does not supply manufacturer values.';

  @override
  String get taskNeedsPlan => 'Enter an interval or a fixed date.';

  @override
  String get intervalNeedsLast =>
      'For an interval AutoBuddy needs the last time it was done.';

  @override
  String get markDone => 'Mark as done';

  @override
  String get doneOn => 'Done on';

  @override
  String get cost => 'Cost';

  @override
  String get nextDueDate => 'Next date';

  @override
  String get serviceHistory => 'Service history';

  @override
  String dueOn(String date) {
    return 'on $date';
  }

  @override
  String dueAt(String value) {
    return 'at $value';
  }

  @override
  String dueIn(String value) {
    return '$value left';
  }

  @override
  String overdueBy(String value) {
    return '$value overdue';
  }

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get mtOil => 'Oil change';

  @override
  String get mtOilFilter => 'Oil filter';

  @override
  String get mtAirFilter => 'Air filter';

  @override
  String get mtCabinFilter => 'Cabin filter';

  @override
  String get mtBrakePads => 'Brake pads';

  @override
  String get mtBrakeDiscs => 'Brake discs';

  @override
  String get mtBrakeFluid => 'Brake fluid';

  @override
  String get mtTimingBelt => 'Timing belt';

  @override
  String get mtTimingChain => 'Timing chain';

  @override
  String get mtSparkPlugs => 'Spark plugs';

  @override
  String get mtGearboxOil => 'Gearbox oil';

  @override
  String get mtCoolant => 'Coolant';

  @override
  String get mtBattery => 'Battery';

  @override
  String get mtTyreChange => 'Tyre change';

  @override
  String get mtTyreTread => 'Check tyre tread';

  @override
  String get mtAircon => 'Air-con service';

  @override
  String get mtInspection => 'Service';

  @override
  String get mtTuv => 'Roadworthiness test';

  @override
  String get mtCustom => 'Custom task';

  @override
  String get addExpense => 'Add cost';

  @override
  String get editExpense => 'Edit cost';

  @override
  String get amount => 'Amount';

  @override
  String get costsEmptyTitle => 'No costs yet';

  @override
  String get costsEmptyBody =>
      'Add fuel, insurance or repairs and see what your car really costs.';

  @override
  String get recurrence => 'Repeats';

  @override
  String get recNone => 'One-off';

  @override
  String get recMonthly => 'Monthly';

  @override
  String get recQuarterly => 'Quarterly';

  @override
  String get recYearly => 'Yearly';

  @override
  String get recurrenceEnd => 'Last payment';

  @override
  String get quantityLitres => 'Amount in litres';

  @override
  String get quantityKg => 'Amount in kg';

  @override
  String get quantityKwh => 'Amount in kWh';

  @override
  String get fullTank => 'Filled up';

  @override
  String get fullCharge => 'Fully charged';

  @override
  String get fullTankHint =>
      'Consumption can only be calculated between two full fills with an odometer reading.';

  @override
  String get costPerKm => 'Cost per km';

  @override
  String get costPerMile => 'Cost per mile';

  @override
  String get consumptionFuel => 'Avg. fuel';

  @override
  String get consumptionPower => 'Avg. electricity';

  @override
  String get notEnoughData => 'Not enough data';

  @override
  String get costsByMonth => 'Costs per month';

  @override
  String get costsByGroup => 'Breakdown';

  @override
  String get consumptionTrend => 'Consumption trend';

  @override
  String comparedPrevMonth(String value) {
    return '$value vs. previous month';
  }

  @override
  String get otherCurrencyHint =>
      'Costs in other currencies are not included here.';

  @override
  String get entries => 'Entries';

  @override
  String get groupEnergy => 'Energy';

  @override
  String get groupInsurance => 'Tax & insurance';

  @override
  String get groupWorkshop => 'Workshop & parts';

  @override
  String get groupOnRoad => 'On the road';

  @override
  String get groupFinance => 'Financing';

  @override
  String get exFuel => 'Fuel';

  @override
  String get exCharging => 'Charging';

  @override
  String get exInsurance => 'Insurance';

  @override
  String get exTax => 'Vehicle tax';

  @override
  String get exRepair => 'Repair';

  @override
  String get exInspection => 'Service';

  @override
  String get exParts => 'Parts';

  @override
  String get exTyres => 'Tyres';

  @override
  String get exTuv => 'Roadworthiness test';

  @override
  String get exParking => 'Parking';

  @override
  String get exToll => 'Toll';

  @override
  String get exWash => 'Car wash';

  @override
  String get exFinancing => 'Loan';

  @override
  String get exLeasing => 'Leasing';

  @override
  String get exOther => 'Other costs';

  @override
  String get account => 'Account';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Device language';

  @override
  String get units => 'Units';

  @override
  String get unitKm => 'Kilometres';

  @override
  String get unitMiles => 'Miles';

  @override
  String get currency => 'Currency';

  @override
  String get notifications => 'Notifications';

  @override
  String get notifTuv => 'Inspection dates';

  @override
  String get notifMaintenance => 'Maintenance';

  @override
  String get notifPayments => 'Recurring payments';

  @override
  String get notifPendingTrips => 'Unconfirmed trips';

  @override
  String get notifDenied => 'Notifications are turned off in system settings.';

  @override
  String get notifEnable => 'Allow notifications';

  @override
  String remSoonTitle(String task) {
    return '$task coming up';
  }

  @override
  String remOverdueTitle(String task) {
    return '$task is overdue';
  }

  @override
  String remPaymentTitle(String task) {
    return 'Payment: $task';
  }

  @override
  String get remPendingTitle => 'Unconfirmed trip';

  @override
  String get privacy => 'Privacy';

  @override
  String get storeRoutes => 'Store routes';

  @override
  String get storeRoutesBody =>
      'Off: GPS points are deleted after each trip and only the distance is kept. Routes always stay on this device.';

  @override
  String get retention => 'Keep routes for';

  @override
  String get deleteRoutes => 'Delete location history';

  @override
  String get deleteRoutesDone => 'Location history deleted';

  @override
  String get exportData => 'Export my data';

  @override
  String get deleteAllData => 'Delete all data on this device';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountBody =>
      'Your account and all data in the cloud and on this device will be permanently deleted.';

  @override
  String get legalDraft =>
      'Draft, not yet legally reviewed. Available in German only.';

  @override
  String get legal => 'Legal';

  @override
  String get syncNow => 'Sync now';

  @override
  String syncOk(String time) {
    return 'Synced: $time';
  }

  @override
  String get syncRunning => 'Syncing …';

  @override
  String get syncFailed => 'Sync failed. We\'ll try again.';

  @override
  String get syncNever => 'Not synced yet';

  @override
  String get licenses => 'Open-source licences';

  @override
  String get backup => 'Backup';

  @override
  String get backupHint =>
      'Keep the file somewhere other than this phone, such as Google Drive or iCloud. It is not encrypted and includes your plate, VIN and the documents in the vehicle file. GPS routes are not included.';

  @override
  String get backupCreate => 'Create backup';

  @override
  String get backupRestore => 'Restore backup';

  @override
  String get backupRestoreBody =>
      'All data on this device will be replaced by the contents of the backup.';

  @override
  String get backupRestored => 'Backup restored';

  @override
  String get backupInvalid =>
      'This file is not a valid AutoBuddy backup. Your data is unchanged.';

  @override
  String get backupNewer =>
      'This backup was made with a newer version. Please update AutoBuddy.';

  @override
  String get backupRecording => 'End the current trip first.';

  @override
  String get recap => 'Recap';

  @override
  String get recapTeaser => 'Your month and year in numbers';

  @override
  String get recapMonth => 'Month';

  @override
  String get recapYear => 'Year';

  @override
  String get recapPrevious => 'Earlier';

  @override
  String get recapNext => 'Later';

  @override
  String get recapEmpty => 'There are no trips or costs for this period yet.';

  @override
  String get recapLongest => 'Longest trip';

  @override
  String get recapWeekday => 'Busiest day of the week';

  @override
  String get recapConsumption => 'Consumption';

  @override
  String recapChange(String value) {
    return '$value vs. the period before';
  }

  @override
  String recapEarth(String value) {
    return 'That\'s $value% of the way around the Earth';
  }

  @override
  String get share => 'Share';

  @override
  String get scanReceipt => 'Scan receipt';

  @override
  String get scanOdometer => 'Photograph odometer';

  @override
  String get scanCheck => 'Please check that everything is correct.';

  @override
  String get scanNothing =>
      'Couldn\'t find anything usable. Please enter it by hand.';

  @override
  String get autoDetect => 'Detect trips automatically';

  @override
  String get trackingAuto => 'Automatic';

  @override
  String get autoDetectHow =>
      'AutoBuddy notices when you drive off and measures the distance even when the app is closed. The first few hundred metres may be missing.';

  @override
  String get autoDetectConfirm =>
      'Detected trips only count once you confirm them. Simply reject buses, trains and other cars.';

  @override
  String get autoDetectPrivacy =>
      'This needs location access set to “Always”. Everything is processed on your iPhone. Turning it off deletes recordings not yet imported.';

  @override
  String get autoDetectBattery =>
      'GPS uses battery. It runs while you drive and briefly to check when you leave your parking spot. Don\'t swipe the app away in the app switcher, or detection may stop.';

  @override
  String get autoDetectReady => 'Detection is active';

  @override
  String get autoDetectNeedsAlways =>
      'In Settings, please set Location to “Always” and turn on “Precise Location”.';

  @override
  String get autoDetectedTitle => 'Trip detected';

  @override
  String get autoDetectedBody =>
      'Was that your car? Open AutoBuddy and confirm the trip.';

  @override
  String get documents => 'Vehicle file';

  @override
  String get documentsHint => 'Invoices, service book, insurance';

  @override
  String documentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents',
      one: '1 document',
    );
    return '$_temp0';
  }

  @override
  String get documentsEmptyTitle => 'No documents yet';

  @override
  String get documentsEmptyBody =>
      'Store invoices, your service book or inspection reports. Everything stays together, ready for a later sale.';

  @override
  String get documentsLocal =>
      'Documents are stored on this device only. They are part of your backup but are not synced with an account.';

  @override
  String get addDocument => 'Add document';

  @override
  String get editDocument => 'Edit document';

  @override
  String get documentScan => 'Scan document';

  @override
  String get documentFile => 'Choose file';

  @override
  String get documentUnsupported =>
      'PDF, JPG and PNG up to 20 MB are supported.';

  @override
  String get documentMissing => 'The file is no longer on this device.';

  @override
  String get documentOpen => 'View document';

  @override
  String get dcInvoice => 'Invoice';

  @override
  String get dcServiceBook => 'Service book';

  @override
  String get dcInspection => 'Inspection report';

  @override
  String get dcRegistration => 'Registration certificate';

  @override
  String get dcTitle => 'Vehicle title';

  @override
  String get dcPurchase => 'Purchase contract';

  @override
  String get dcWarranty => 'Warranty';

  @override
  String get report => 'Sales folder';

  @override
  String get reportBody =>
      'Combines vehicle data, mileage history, maintenance and the selected documents in one PDF. You see it before you share it.';

  @override
  String get reportIds => 'Plate and VIN';

  @override
  String get reportCosts => 'Workshop costs with amounts';

  @override
  String get reportNotes => 'Notes on maintenance and costs';

  @override
  String get reportDocuments => 'Attach documents';

  @override
  String get reportPrivacy =>
      'Invoices often show your name and address. Check the folder before you pass it on.';

  @override
  String get reportCreate => 'Create PDF';

  @override
  String get reportSeparate =>
      'PDF files that could not be inserted are shared separately.';

  @override
  String get reportMileage => 'Mileage history';

  @override
  String get reportAttachments => 'Attachments';

  @override
  String reportDisclaimer(String date) {
    return 'Created with AutoBuddy on $date. All details are based on the owner\'s own entries and have not been verified.';
  }

  @override
  String signOutDocuments(String documents) {
    return 'Caution: your vehicle file ($documents) is stored on this device only and will be lost when you sign out. Create a backup first.';
  }
}
