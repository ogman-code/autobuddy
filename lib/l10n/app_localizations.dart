import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('tr'),
  ];

  /// No description provided for @navHome.
  ///
  /// In de, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navGarage.
  ///
  /// In de, this message translates to:
  /// **'Garage'**
  String get navGarage;

  /// No description provided for @navTrips.
  ///
  /// In de, this message translates to:
  /// **'Fahrten'**
  String get navTrips;

  /// No description provided for @navCosts.
  ///
  /// In de, this message translates to:
  /// **'Kosten'**
  String get navCosts;

  /// No description provided for @navProfile.
  ///
  /// In de, this message translates to:
  /// **'Profil'**
  String get navProfile;

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get edit;

  /// No description provided for @add.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen'**
  String get add;

  /// No description provided for @next.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get next;

  /// No description provided for @retry.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get retry;

  /// No description provided for @all.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get all;

  /// No description provided for @noValue.
  ///
  /// In de, this message translates to:
  /// **'Keine Angabe'**
  String get noValue;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'Wirklich löschen?'**
  String get deleteConfirmTitle;

  /// No description provided for @deleteConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Das lässt sich nicht rückgängig machen.'**
  String get deleteConfirmBody;

  /// No description provided for @errorGeneric.
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt. Bitte versuche es erneut.'**
  String get errorGeneric;

  /// No description provided for @fieldRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte ausfüllen'**
  String get fieldRequired;

  /// No description provided for @invalidNumber.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine gültige Zahl eingeben'**
  String get invalidNumber;

  /// No description provided for @today.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get today;

  /// No description provided for @thisMonth.
  ///
  /// In de, this message translates to:
  /// **'Dieser Monat'**
  String get thisMonth;

  /// No description provided for @thisYear.
  ///
  /// In de, this message translates to:
  /// **'Dieses Jahr'**
  String get thisYear;

  /// No description provided for @date.
  ///
  /// In de, this message translates to:
  /// **'Datum'**
  String get date;

  /// No description provided for @note.
  ///
  /// In de, this message translates to:
  /// **'Notiz'**
  String get note;

  /// No description provided for @removeDate.
  ///
  /// In de, this message translates to:
  /// **'Datum entfernen'**
  String get removeDate;

  /// No description provided for @onbTitle1.
  ///
  /// In de, this message translates to:
  /// **'Dein Auto. Alles im Blick.'**
  String get onbTitle1;

  /// No description provided for @onbBody1.
  ///
  /// In de, this message translates to:
  /// **'Kilometerstand, Wartung, TÜV und Kosten für jedes deiner Fahrzeuge, egal welche Marke.'**
  String get onbBody1;

  /// No description provided for @onbTitle2.
  ///
  /// In de, this message translates to:
  /// **'Der Tacho denkt mit'**
  String get onbTitle2;

  /// No description provided for @onbBody2.
  ///
  /// In de, this message translates to:
  /// **'Trage einmal deinen Tachostand ein. Bestätigte Fahrten zählen dazu, Bus, Bahn und fremde Autos nicht.'**
  String get onbBody2;

  /// No description provided for @onbTitle3.
  ///
  /// In de, this message translates to:
  /// **'Deine Daten bleiben deine'**
  String get onbTitle3;

  /// No description provided for @onbBody3.
  ///
  /// In de, this message translates to:
  /// **'AutoBuddy funktioniert ohne Konto und offline. Streckenverläufe speichern wir nur, wenn du es erlaubst.'**
  String get onbBody3;

  /// No description provided for @onbAcceptTerms.
  ///
  /// In de, this message translates to:
  /// **'Ich akzeptiere die Nutzungsbedingungen und habe die Datenschutzhinweise gelesen.'**
  String get onbAcceptTerms;

  /// No description provided for @onbStartGuest.
  ///
  /// In de, this message translates to:
  /// **'Ohne Konto starten'**
  String get onbStartGuest;

  /// No description provided for @onbSignIn.
  ///
  /// In de, this message translates to:
  /// **'Anmelden oder registrieren'**
  String get onbSignIn;

  /// No description provided for @termsOfUse.
  ///
  /// In de, this message translates to:
  /// **'Nutzungsbedingungen'**
  String get termsOfUse;

  /// No description provided for @privacyPolicy.
  ///
  /// In de, this message translates to:
  /// **'Datenschutzhinweise'**
  String get privacyPolicy;

  /// No description provided for @signIn.
  ///
  /// In de, this message translates to:
  /// **'Anmelden'**
  String get signIn;

  /// No description provided for @signUp.
  ///
  /// In de, this message translates to:
  /// **'Registrieren'**
  String get signUp;

  /// No description provided for @signOut.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get signOut;

  /// No description provided for @email.
  ///
  /// In de, this message translates to:
  /// **'E-Mail'**
  String get email;

  /// No description provided for @password.
  ///
  /// In de, this message translates to:
  /// **'Passwort'**
  String get password;

  /// No description provided for @newPassword.
  ///
  /// In de, this message translates to:
  /// **'Neues Passwort'**
  String get newPassword;

  /// No description provided for @emailInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine gültige E-Mail-Adresse eingeben'**
  String get emailInvalid;

  /// No description provided for @passwordTooShort.
  ///
  /// In de, this message translates to:
  /// **'Mindestens 8 Zeichen'**
  String get passwordTooShort;

  /// No description provided for @forgotPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort vergessen?'**
  String get forgotPassword;

  /// No description provided for @resetSent.
  ///
  /// In de, this message translates to:
  /// **'Falls ein Konto zu dieser Adresse existiert, haben wir dir einen Link geschickt.'**
  String get resetSent;

  /// No description provided for @sendResetLink.
  ///
  /// In de, this message translates to:
  /// **'Link zum Zurücksetzen senden'**
  String get sendResetLink;

  /// No description provided for @verifyEmail.
  ///
  /// In de, this message translates to:
  /// **'Fast fertig: Bestätige deine Adresse über den Link in der E-Mail und melde dich dann an.'**
  String get verifyEmail;

  /// No description provided for @passwordChanged.
  ///
  /// In de, this message translates to:
  /// **'Passwort geändert'**
  String get passwordChanged;

  /// No description provided for @continueApple.
  ///
  /// In de, this message translates to:
  /// **'Mit Apple fortfahren'**
  String get continueApple;

  /// No description provided for @continueGoogle.
  ///
  /// In de, this message translates to:
  /// **'Mit Google fortfahren'**
  String get continueGoogle;

  /// No description provided for @authInvalid.
  ///
  /// In de, this message translates to:
  /// **'E-Mail oder Passwort stimmt nicht.'**
  String get authInvalid;

  /// No description provided for @authNotConfirmed.
  ///
  /// In de, this message translates to:
  /// **'Bitte bestätige zuerst deine E-Mail-Adresse.'**
  String get authNotConfirmed;

  /// No description provided for @authRateLimited.
  ///
  /// In de, this message translates to:
  /// **'Zu viele Versuche. Bitte warte kurz.'**
  String get authRateLimited;

  /// No description provided for @noConnection.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung. Deine lokalen Daten bleiben nutzbar.'**
  String get noConnection;

  /// No description provided for @cloudNotConfigured.
  ///
  /// In de, this message translates to:
  /// **'In dieser App-Version ist kein Cloud-Konto eingerichtet. Deine Daten bleiben auf diesem Gerät.'**
  String get cloudNotConfigured;

  /// No description provided for @guestMode.
  ///
  /// In de, this message translates to:
  /// **'Gastmodus'**
  String get guestMode;

  /// No description provided for @guestModeBody.
  ///
  /// In de, this message translates to:
  /// **'Alle Daten liegen nur auf diesem Gerät.'**
  String get guestModeBody;

  /// No description provided for @signOutBody.
  ///
  /// In de, this message translates to:
  /// **'Deine Daten werden synchronisiert und danach von diesem Gerät entfernt.'**
  String get signOutBody;

  /// No description provided for @signOutUnsynced.
  ///
  /// In de, this message translates to:
  /// **'Die Synchronisierung ist fehlgeschlagen. Wenn du dich trotzdem abmeldest, gehen nicht gesicherte Änderungen verloren.'**
  String get signOutUnsynced;

  /// No description provided for @signOutAnyway.
  ///
  /// In de, this message translates to:
  /// **'Trotzdem abmelden'**
  String get signOutAnyway;

  /// No description provided for @addVehicle.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeug hinzufügen'**
  String get addVehicle;

  /// No description provided for @editVehicle.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeug bearbeiten'**
  String get editVehicle;

  /// No description provided for @garageEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Deine Garage ist noch leer'**
  String get garageEmptyTitle;

  /// No description provided for @garageEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Füge dein erstes Fahrzeug hinzu. Marke, Modell und Tachostand genügen.'**
  String get garageEmptyBody;

  /// No description provided for @activeVehicle.
  ///
  /// In de, this message translates to:
  /// **'Ausgewählt'**
  String get activeVehicle;

  /// No description provided for @selectVehicle.
  ///
  /// In de, this message translates to:
  /// **'Als aktives Fahrzeug wählen'**
  String get selectVehicle;

  /// No description provided for @make.
  ///
  /// In de, this message translates to:
  /// **'Marke'**
  String get make;

  /// No description provided for @model.
  ///
  /// In de, this message translates to:
  /// **'Modell'**
  String get model;

  /// No description provided for @modelYear.
  ///
  /// In de, this message translates to:
  /// **'Baujahr'**
  String get modelYear;

  /// No description provided for @firstRegistration.
  ///
  /// In de, this message translates to:
  /// **'Erstzulassung'**
  String get firstRegistration;

  /// No description provided for @plate.
  ///
  /// In de, this message translates to:
  /// **'Kennzeichen'**
  String get plate;

  /// No description provided for @vin.
  ///
  /// In de, this message translates to:
  /// **'FIN (Fahrgestellnummer)'**
  String get vin;

  /// No description provided for @vinInvalid.
  ///
  /// In de, this message translates to:
  /// **'Eine FIN hat 17 Zeichen ohne I, O und Q'**
  String get vinInvalid;

  /// No description provided for @fuelType.
  ///
  /// In de, this message translates to:
  /// **'Antrieb'**
  String get fuelType;

  /// No description provided for @engine.
  ///
  /// In de, this message translates to:
  /// **'Motorisierung'**
  String get engine;

  /// No description provided for @power.
  ///
  /// In de, this message translates to:
  /// **'Leistung'**
  String get power;

  /// No description provided for @powerKw.
  ///
  /// In de, this message translates to:
  /// **'Leistung in kW'**
  String get powerKw;

  /// No description provided for @purchaseDate.
  ///
  /// In de, this message translates to:
  /// **'Kaufdatum'**
  String get purchaseDate;

  /// No description provided for @purchasePrice.
  ///
  /// In de, this message translates to:
  /// **'Kaufpreis'**
  String get purchasePrice;

  /// No description provided for @vehicleColor.
  ///
  /// In de, this message translates to:
  /// **'Farbe'**
  String get vehicleColor;

  /// No description provided for @vehiclePhoto.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeugfoto'**
  String get vehiclePhoto;

  /// No description provided for @photoCamera.
  ///
  /// In de, this message translates to:
  /// **'Foto aufnehmen'**
  String get photoCamera;

  /// No description provided for @photoGallery.
  ///
  /// In de, this message translates to:
  /// **'Aus Galerie wählen'**
  String get photoGallery;

  /// No description provided for @photoRemove.
  ///
  /// In de, this message translates to:
  /// **'Foto entfernen'**
  String get photoRemove;

  /// No description provided for @sectionBasics.
  ///
  /// In de, this message translates to:
  /// **'Grunddaten'**
  String get sectionBasics;

  /// No description provided for @sectionTech.
  ///
  /// In de, this message translates to:
  /// **'Technik'**
  String get sectionTech;

  /// No description provided for @sectionPurchase.
  ///
  /// In de, this message translates to:
  /// **'Kauf'**
  String get sectionPurchase;

  /// No description provided for @deleteVehicleBody.
  ///
  /// In de, this message translates to:
  /// **'Fahrten, Wartungen, Kosten und Dokumente dieses Fahrzeugs werden ebenfalls gelöscht.'**
  String get deleteVehicleBody;

  /// No description provided for @fuelPetrol.
  ///
  /// In de, this message translates to:
  /// **'Benzin'**
  String get fuelPetrol;

  /// No description provided for @fuelDiesel.
  ///
  /// In de, this message translates to:
  /// **'Diesel'**
  String get fuelDiesel;

  /// No description provided for @fuelHybrid.
  ///
  /// In de, this message translates to:
  /// **'Hybrid'**
  String get fuelHybrid;

  /// No description provided for @fuelPhev.
  ///
  /// In de, this message translates to:
  /// **'Plug-in-Hybrid'**
  String get fuelPhev;

  /// No description provided for @fuelElectric.
  ///
  /// In de, this message translates to:
  /// **'Elektro'**
  String get fuelElectric;

  /// No description provided for @fuelLpg.
  ///
  /// In de, this message translates to:
  /// **'LPG'**
  String get fuelLpg;

  /// No description provided for @fuelCng.
  ///
  /// In de, this message translates to:
  /// **'CNG'**
  String get fuelCng;

  /// No description provided for @odometer.
  ///
  /// In de, this message translates to:
  /// **'Kilometerstand'**
  String get odometer;

  /// No description provided for @odometerEstimated.
  ///
  /// In de, this message translates to:
  /// **'Geschätzt'**
  String get odometerEstimated;

  /// No description provided for @odometerConfirmed.
  ///
  /// In de, this message translates to:
  /// **'Vom Tacho bestätigt'**
  String get odometerConfirmed;

  /// No description provided for @odometerSince.
  ///
  /// In de, this message translates to:
  /// **'{distance} seit Bestätigung am {date}'**
  String odometerSince(String distance, String date);

  /// No description provided for @correctOdometer.
  ///
  /// In de, this message translates to:
  /// **'Tachostand eingeben'**
  String get correctOdometer;

  /// No description provided for @correctOdometerBody.
  ///
  /// In de, this message translates to:
  /// **'Lies den Wert direkt vom Tacho ab. Ab dann zählen nur neue bestätigte Fahrten dazu.'**
  String get correctOdometerBody;

  /// No description provided for @odometerLower.
  ///
  /// In de, this message translates to:
  /// **'Der Wert liegt unter dem letzten bestätigten Stand ({value}). Trotzdem speichern?'**
  String odometerLower(String value);

  /// No description provided for @odometerHistory.
  ///
  /// In de, this message translates to:
  /// **'Korrekturhistorie'**
  String get odometerHistory;

  /// No description provided for @odometerDeviation.
  ///
  /// In de, this message translates to:
  /// **'Abweichung zur Schätzung: {value}'**
  String odometerDeviation(String value);

  /// No description provided for @sourceManual.
  ///
  /// In de, this message translates to:
  /// **'Manuell'**
  String get sourceManual;

  /// No description provided for @sourceGps.
  ///
  /// In de, this message translates to:
  /// **'GPS'**
  String get sourceGps;

  /// No description provided for @sourceObd.
  ///
  /// In de, this message translates to:
  /// **'OBD2'**
  String get sourceObd;

  /// No description provided for @sourceManufacturer.
  ///
  /// In de, this message translates to:
  /// **'Hersteller'**
  String get sourceManufacturer;

  /// No description provided for @sourceOcr.
  ///
  /// In de, this message translates to:
  /// **'Fotoerkennung'**
  String get sourceOcr;

  /// No description provided for @odometerLimits.
  ///
  /// In de, this message translates to:
  /// **'Geschätzt heißt: letzter Tachowert plus bestätigte Fahrten. Fahrten ohne dein Handy fehlen darin.'**
  String get odometerLimits;

  /// No description provided for @lastTrip.
  ///
  /// In de, this message translates to:
  /// **'Letzte Fahrt'**
  String get lastTrip;

  /// No description provided for @noTripYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fahrt'**
  String get noTripYet;

  /// No description provided for @monthlyCosts.
  ///
  /// In de, this message translates to:
  /// **'Kosten im Monat'**
  String get monthlyCosts;

  /// No description provided for @nextService.
  ///
  /// In de, this message translates to:
  /// **'Nächster Service'**
  String get nextService;

  /// No description provided for @nextTuv.
  ///
  /// In de, this message translates to:
  /// **'TÜV/HU'**
  String get nextTuv;

  /// No description provided for @notPlanned.
  ///
  /// In de, this message translates to:
  /// **'Nicht geplant'**
  String get notPlanned;

  /// No description provided for @openTasks.
  ///
  /// In de, this message translates to:
  /// **'Offene Wartungen'**
  String get openTasks;

  /// No description provided for @vehicleStatus.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeugstatus'**
  String get vehicleStatus;

  /// No description provided for @statusOk.
  ///
  /// In de, this message translates to:
  /// **'Alles in Ordnung'**
  String get statusOk;

  /// No description provided for @statusSoon.
  ///
  /// In de, this message translates to:
  /// **'Steht bevor'**
  String get statusSoon;

  /// No description provided for @statusOverdue.
  ///
  /// In de, this message translates to:
  /// **'Überfällig'**
  String get statusOverdue;

  /// No description provided for @statusUnplanned.
  ///
  /// In de, this message translates to:
  /// **'Intervall fehlt'**
  String get statusUnplanned;

  /// No description provided for @trackingStatus.
  ///
  /// In de, this message translates to:
  /// **'Fahrterkennung'**
  String get trackingStatus;

  /// No description provided for @trackingManual.
  ///
  /// In de, this message translates to:
  /// **'Manuell starten'**
  String get trackingManual;

  /// No description provided for @trackingRunning.
  ///
  /// In de, this message translates to:
  /// **'Fahrt läuft'**
  String get trackingRunning;

  /// No description provided for @startTrip.
  ///
  /// In de, this message translates to:
  /// **'Fahrt starten'**
  String get startTrip;

  /// No description provided for @pendingTripsBanner.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Fahrt wartet auf Bestätigung} other{{count} Fahrten warten auf Bestätigung}}'**
  String pendingTripsBanner(int count);

  /// No description provided for @tripsEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Fahrten'**
  String get tripsEmptyTitle;

  /// No description provided for @tripsEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Starte eine Aufzeichnung per GPS oder trage eine Fahrt von Hand ein.'**
  String get tripsEmptyBody;

  /// No description provided for @tripsNoMatch.
  ///
  /// In de, this message translates to:
  /// **'Keine Fahrten für diese Auswahl'**
  String get tripsNoMatch;

  /// No description provided for @addTrip.
  ///
  /// In de, this message translates to:
  /// **'Fahrt eintragen'**
  String get addTrip;

  /// No description provided for @editTrip.
  ///
  /// In de, this message translates to:
  /// **'Fahrt bearbeiten'**
  String get editTrip;

  /// No description provided for @distance.
  ///
  /// In de, this message translates to:
  /// **'Strecke'**
  String get distance;

  /// No description provided for @duration.
  ///
  /// In de, this message translates to:
  /// **'Dauer'**
  String get duration;

  /// No description provided for @avgSpeed.
  ///
  /// In de, this message translates to:
  /// **'Ø Tempo'**
  String get avgSpeed;

  /// No description provided for @startTime.
  ///
  /// In de, this message translates to:
  /// **'Beginn'**
  String get startTime;

  /// No description provided for @endTime.
  ///
  /// In de, this message translates to:
  /// **'Ende'**
  String get endTime;

  /// No description provided for @startPlace.
  ///
  /// In de, this message translates to:
  /// **'Startort'**
  String get startPlace;

  /// No description provided for @endPlace.
  ///
  /// In de, this message translates to:
  /// **'Zielort'**
  String get endPlace;

  /// No description provided for @category.
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get category;

  /// No description provided for @vehicle.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeug'**
  String get vehicle;

  /// No description provided for @catPrivate.
  ///
  /// In de, this message translates to:
  /// **'Privat'**
  String get catPrivate;

  /// No description provided for @catBusiness.
  ///
  /// In de, this message translates to:
  /// **'Geschäftlich'**
  String get catBusiness;

  /// No description provided for @catCommute.
  ///
  /// In de, this message translates to:
  /// **'Arbeitsweg'**
  String get catCommute;

  /// No description provided for @catOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get catOther;

  /// No description provided for @statusPending.
  ///
  /// In de, this message translates to:
  /// **'Unbestätigt'**
  String get statusPending;

  /// No description provided for @statusConfirmed.
  ///
  /// In de, this message translates to:
  /// **'Bestätigt'**
  String get statusConfirmed;

  /// No description provided for @statusRejected.
  ///
  /// In de, this message translates to:
  /// **'Nicht gezählt'**
  String get statusRejected;

  /// No description provided for @pendingQuestion.
  ///
  /// In de, this message translates to:
  /// **'Wir haben eine Fahrt über {distance} erkannt. Bist du mit deinem registrierten Fahrzeug gefahren?'**
  String pendingQuestion(String distance);

  /// No description provided for @answerMine.
  ///
  /// In de, this message translates to:
  /// **'Ja, mit meinem Fahrzeug'**
  String get answerMine;

  /// No description provided for @answerOther.
  ///
  /// In de, this message translates to:
  /// **'Anderes Fahrzeug'**
  String get answerOther;

  /// No description provided for @answerTransit.
  ///
  /// In de, this message translates to:
  /// **'Bus oder Bahn'**
  String get answerTransit;

  /// No description provided for @answerIgnore.
  ///
  /// In de, this message translates to:
  /// **'Fahrt ignorieren'**
  String get answerIgnore;

  /// No description provided for @tripBeforeAnchor.
  ///
  /// In de, this message translates to:
  /// **'Diese Fahrt liegt vor der letzten Tachobestätigung. Sie ist dort schon enthalten und ändert den Kilometerstand nicht.'**
  String get tripBeforeAnchor;

  /// No description provided for @tripOverlap.
  ///
  /// In de, this message translates to:
  /// **'Zu dieser Zeit gibt es für das Fahrzeug schon eine Fahrt.'**
  String get tripOverlap;

  /// No description provided for @tripEndBeforeStart.
  ///
  /// In de, this message translates to:
  /// **'Das Ende muss nach dem Beginn liegen.'**
  String get tripEndBeforeStart;

  /// No description provided for @tripInFuture.
  ///
  /// In de, this message translates to:
  /// **'Die Fahrt darf nicht in der Zukunft liegen.'**
  String get tripInFuture;

  /// No description provided for @tripTooFast.
  ///
  /// In de, this message translates to:
  /// **'Strecke und Dauer passen nicht zusammen.'**
  String get tripTooFast;

  /// No description provided for @logbookLegal.
  ///
  /// In de, this message translates to:
  /// **'Dieses Fahrtenbuch ist nicht als finanzamtkonform geprüft.'**
  String get logbookLegal;

  /// No description provided for @tripCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Fahrt} other{{count} Fahrten}}'**
  String tripCount(int count);

  /// No description provided for @recordingTitle.
  ///
  /// In de, this message translates to:
  /// **'Fahrt aufzeichnen'**
  String get recordingTitle;

  /// No description provided for @recordingHint.
  ///
  /// In de, this message translates to:
  /// **'AutoBuddy misst die Strecke per GPS, auch bei gesperrtem Bildschirm. Beende die Fahrt am Ziel; nach 15 Minuten Stillstand endet sie von selbst.'**
  String get recordingHint;

  /// No description provided for @recordingStart.
  ///
  /// In de, this message translates to:
  /// **'Aufzeichnung starten'**
  String get recordingStart;

  /// No description provided for @recordingStop.
  ///
  /// In de, this message translates to:
  /// **'Fahrt beenden'**
  String get recordingStop;

  /// No description provided for @recordingWaiting.
  ///
  /// In de, this message translates to:
  /// **'Warte auf GPS-Signal'**
  String get recordingWaiting;

  /// No description provided for @recordingPaused.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeug steht'**
  String get recordingPaused;

  /// No description provided for @recordingActive.
  ///
  /// In de, this message translates to:
  /// **'Aufzeichnung läuft'**
  String get recordingActive;

  /// No description provided for @recordingSaved.
  ///
  /// In de, this message translates to:
  /// **'Fahrt gespeichert: {distance}'**
  String recordingSaved(String distance);

  /// No description provided for @recordingTooShort.
  ///
  /// In de, this message translates to:
  /// **'Strecke zu kurz, nichts gespeichert.'**
  String get recordingTooShort;

  /// No description provided for @recordingInterrupted.
  ///
  /// In de, this message translates to:
  /// **'Der Standortzugriff wurde beendet. Die bisherige Strecke liegt unbestätigt im Fahrtenbuch.'**
  String get recordingInterrupted;

  /// No description provided for @locationRationale.
  ///
  /// In de, this message translates to:
  /// **'Zum Messen der Strecke braucht AutoBuddy deinen Standort, und zwar nur während einer laufenden Aufzeichnung.'**
  String get locationRationale;

  /// No description provided for @locationDenied.
  ///
  /// In de, this message translates to:
  /// **'Standortzugriff abgelehnt. Du kannst Fahrten weiterhin von Hand eintragen.'**
  String get locationDenied;

  /// No description provided for @locationServiceOff.
  ///
  /// In de, this message translates to:
  /// **'Die Ortungsdienste sind ausgeschaltet.'**
  String get locationServiceOff;

  /// No description provided for @openSettings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen öffnen'**
  String get openSettings;

  /// No description provided for @recordingNotifTitle.
  ///
  /// In de, this message translates to:
  /// **'AutoBuddy zeichnet deine Fahrt auf'**
  String get recordingNotifTitle;

  /// No description provided for @recordingNotifBody.
  ///
  /// In de, this message translates to:
  /// **'Tippe, um die Fahrt anzusehen oder zu beenden.'**
  String get recordingNotifBody;

  /// No description provided for @autoDetectionInfo.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Erkennung im Hintergrund (Bluetooth, Bewegungssensoren) ist noch in Entwicklung. Bis dahin startest du Aufzeichnungen selbst.'**
  String get autoDetectionInfo;

  /// No description provided for @maintenance.
  ///
  /// In de, this message translates to:
  /// **'Wartung'**
  String get maintenance;

  /// No description provided for @addTask.
  ///
  /// In de, this message translates to:
  /// **'Wartung planen'**
  String get addTask;

  /// No description provided for @editTask.
  ///
  /// In de, this message translates to:
  /// **'Wartung bearbeiten'**
  String get editTask;

  /// No description provided for @maintenanceEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Wartung geplant. Lege Ölwechsel, Inspektion oder TÜV an, und AutoBuddy erinnert dich rechtzeitig.'**
  String get maintenanceEmpty;

  /// No description provided for @taskType.
  ///
  /// In de, this message translates to:
  /// **'Art der Wartung'**
  String get taskType;

  /// No description provided for @taskTitle.
  ///
  /// In de, this message translates to:
  /// **'Bezeichnung'**
  String get taskTitle;

  /// No description provided for @intervalKm.
  ///
  /// In de, this message translates to:
  /// **'Intervall (Strecke)'**
  String get intervalKm;

  /// No description provided for @intervalMonths.
  ///
  /// In de, this message translates to:
  /// **'Intervall in Monaten'**
  String get intervalMonths;

  /// No description provided for @fixedDueDate.
  ///
  /// In de, this message translates to:
  /// **'Fester Termin'**
  String get fixedDueDate;

  /// No description provided for @lastDoneDate.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt erledigt am'**
  String get lastDoneDate;

  /// No description provided for @lastDoneKm.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt erledigt bei'**
  String get lastDoneKm;

  /// No description provided for @intervalHint.
  ///
  /// In de, this message translates to:
  /// **'Die richtigen Intervalle stehen im Serviceheft oder Handbuch deines Fahrzeugs. AutoBuddy gibt keine Herstellerwerte vor.'**
  String get intervalHint;

  /// No description provided for @taskNeedsPlan.
  ///
  /// In de, this message translates to:
  /// **'Gib ein Intervall oder einen festen Termin an.'**
  String get taskNeedsPlan;

  /// No description provided for @intervalNeedsLast.
  ///
  /// In de, this message translates to:
  /// **'Für ein Intervall braucht AutoBuddy den letzten Stand.'**
  String get intervalNeedsLast;

  /// No description provided for @markDone.
  ///
  /// In de, this message translates to:
  /// **'Als erledigt eintragen'**
  String get markDone;

  /// No description provided for @doneOn.
  ///
  /// In de, this message translates to:
  /// **'Erledigt am'**
  String get doneOn;

  /// No description provided for @cost.
  ///
  /// In de, this message translates to:
  /// **'Kosten'**
  String get cost;

  /// No description provided for @nextDueDate.
  ///
  /// In de, this message translates to:
  /// **'Nächster Termin'**
  String get nextDueDate;

  /// No description provided for @serviceHistory.
  ///
  /// In de, this message translates to:
  /// **'Wartungshistorie'**
  String get serviceHistory;

  /// No description provided for @dueOn.
  ///
  /// In de, this message translates to:
  /// **'am {date}'**
  String dueOn(String date);

  /// No description provided for @dueAt.
  ///
  /// In de, this message translates to:
  /// **'bei {value}'**
  String dueAt(String value);

  /// No description provided for @dueIn.
  ///
  /// In de, this message translates to:
  /// **'noch {value}'**
  String dueIn(String value);

  /// No description provided for @overdueBy.
  ///
  /// In de, this message translates to:
  /// **'{value} überfällig'**
  String overdueBy(String value);

  /// No description provided for @daysCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Tag} other{{count} Tage}}'**
  String daysCount(int count);

  /// No description provided for @mtOil.
  ///
  /// In de, this message translates to:
  /// **'Ölwechsel'**
  String get mtOil;

  /// No description provided for @mtOilFilter.
  ///
  /// In de, this message translates to:
  /// **'Ölfilter'**
  String get mtOilFilter;

  /// No description provided for @mtAirFilter.
  ///
  /// In de, this message translates to:
  /// **'Luftfilter'**
  String get mtAirFilter;

  /// No description provided for @mtCabinFilter.
  ///
  /// In de, this message translates to:
  /// **'Innenraumfilter'**
  String get mtCabinFilter;

  /// No description provided for @mtBrakePads.
  ///
  /// In de, this message translates to:
  /// **'Bremsbeläge'**
  String get mtBrakePads;

  /// No description provided for @mtBrakeDiscs.
  ///
  /// In de, this message translates to:
  /// **'Bremsscheiben'**
  String get mtBrakeDiscs;

  /// No description provided for @mtBrakeFluid.
  ///
  /// In de, this message translates to:
  /// **'Bremsflüssigkeit'**
  String get mtBrakeFluid;

  /// No description provided for @mtTimingBelt.
  ///
  /// In de, this message translates to:
  /// **'Zahnriemen'**
  String get mtTimingBelt;

  /// No description provided for @mtTimingChain.
  ///
  /// In de, this message translates to:
  /// **'Steuerkette'**
  String get mtTimingChain;

  /// No description provided for @mtSparkPlugs.
  ///
  /// In de, this message translates to:
  /// **'Zündkerzen'**
  String get mtSparkPlugs;

  /// No description provided for @mtGearboxOil.
  ///
  /// In de, this message translates to:
  /// **'Getriebeöl'**
  String get mtGearboxOil;

  /// No description provided for @mtCoolant.
  ///
  /// In de, this message translates to:
  /// **'Kühlmittel'**
  String get mtCoolant;

  /// No description provided for @mtBattery.
  ///
  /// In de, this message translates to:
  /// **'Batterie'**
  String get mtBattery;

  /// No description provided for @mtTyreChange.
  ///
  /// In de, this message translates to:
  /// **'Reifenwechsel'**
  String get mtTyreChange;

  /// No description provided for @mtTyreTread.
  ///
  /// In de, this message translates to:
  /// **'Reifenprofil prüfen'**
  String get mtTyreTread;

  /// No description provided for @mtAircon.
  ///
  /// In de, this message translates to:
  /// **'Klimaanlagenservice'**
  String get mtAircon;

  /// No description provided for @mtInspection.
  ///
  /// In de, this message translates to:
  /// **'Inspektion'**
  String get mtInspection;

  /// No description provided for @mtTuv.
  ///
  /// In de, this message translates to:
  /// **'TÜV/HU'**
  String get mtTuv;

  /// No description provided for @mtCustom.
  ///
  /// In de, this message translates to:
  /// **'Eigene Aufgabe'**
  String get mtCustom;

  /// No description provided for @addExpense.
  ///
  /// In de, this message translates to:
  /// **'Kosten erfassen'**
  String get addExpense;

  /// No description provided for @editExpense.
  ///
  /// In de, this message translates to:
  /// **'Kosten bearbeiten'**
  String get editExpense;

  /// No description provided for @amount.
  ///
  /// In de, this message translates to:
  /// **'Betrag'**
  String get amount;

  /// No description provided for @costsEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Kosten'**
  String get costsEmptyTitle;

  /// No description provided for @costsEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Erfasse Tanken, Versicherung oder Reparaturen und sieh, was dein Auto wirklich kostet.'**
  String get costsEmptyBody;

  /// No description provided for @recurrence.
  ///
  /// In de, this message translates to:
  /// **'Wiederholung'**
  String get recurrence;

  /// No description provided for @recNone.
  ///
  /// In de, this message translates to:
  /// **'Einmalig'**
  String get recNone;

  /// No description provided for @recMonthly.
  ///
  /// In de, this message translates to:
  /// **'Monatlich'**
  String get recMonthly;

  /// No description provided for @recQuarterly.
  ///
  /// In de, this message translates to:
  /// **'Vierteljährlich'**
  String get recQuarterly;

  /// No description provided for @recYearly.
  ///
  /// In de, this message translates to:
  /// **'Jährlich'**
  String get recYearly;

  /// No description provided for @recurrenceEnd.
  ///
  /// In de, this message translates to:
  /// **'Letzte Zahlung'**
  String get recurrenceEnd;

  /// No description provided for @quantityLitres.
  ///
  /// In de, this message translates to:
  /// **'Menge in Litern'**
  String get quantityLitres;

  /// No description provided for @quantityKg.
  ///
  /// In de, this message translates to:
  /// **'Menge in kg'**
  String get quantityKg;

  /// No description provided for @quantityKwh.
  ///
  /// In de, this message translates to:
  /// **'Menge in kWh'**
  String get quantityKwh;

  /// No description provided for @fullTank.
  ///
  /// In de, this message translates to:
  /// **'Vollgetankt'**
  String get fullTank;

  /// No description provided for @fullCharge.
  ///
  /// In de, this message translates to:
  /// **'Vollgeladen'**
  String get fullCharge;

  /// No description provided for @fullTankHint.
  ///
  /// In de, this message translates to:
  /// **'Der Verbrauch lässt sich nur zwischen zwei vollen Füllungen mit Tachostand berechnen.'**
  String get fullTankHint;

  /// No description provided for @costPerKm.
  ///
  /// In de, this message translates to:
  /// **'Kosten pro km'**
  String get costPerKm;

  /// No description provided for @costPerMile.
  ///
  /// In de, this message translates to:
  /// **'Kosten pro Meile'**
  String get costPerMile;

  /// No description provided for @consumptionFuel.
  ///
  /// In de, this message translates to:
  /// **'Ø Kraftstoff'**
  String get consumptionFuel;

  /// No description provided for @consumptionPower.
  ///
  /// In de, this message translates to:
  /// **'Ø Strom'**
  String get consumptionPower;

  /// No description provided for @notEnoughData.
  ///
  /// In de, this message translates to:
  /// **'Zu wenig Daten'**
  String get notEnoughData;

  /// No description provided for @costsByMonth.
  ///
  /// In de, this message translates to:
  /// **'Kosten pro Monat'**
  String get costsByMonth;

  /// No description provided for @costsByGroup.
  ///
  /// In de, this message translates to:
  /// **'Verteilung'**
  String get costsByGroup;

  /// No description provided for @consumptionTrend.
  ///
  /// In de, this message translates to:
  /// **'Verbrauchsverlauf'**
  String get consumptionTrend;

  /// No description provided for @comparedPrevMonth.
  ///
  /// In de, this message translates to:
  /// **'{value} gegenüber Vormonat'**
  String comparedPrevMonth(String value);

  /// No description provided for @otherCurrencyHint.
  ///
  /// In de, this message translates to:
  /// **'Kosten in anderen Währungen sind hier nicht enthalten.'**
  String get otherCurrencyHint;

  /// No description provided for @entries.
  ///
  /// In de, this message translates to:
  /// **'Einträge'**
  String get entries;

  /// No description provided for @groupEnergy.
  ///
  /// In de, this message translates to:
  /// **'Energie'**
  String get groupEnergy;

  /// No description provided for @groupInsurance.
  ///
  /// In de, this message translates to:
  /// **'Steuer & Versicherung'**
  String get groupInsurance;

  /// No description provided for @groupWorkshop.
  ///
  /// In de, this message translates to:
  /// **'Werkstatt & Teile'**
  String get groupWorkshop;

  /// No description provided for @groupOnRoad.
  ///
  /// In de, this message translates to:
  /// **'Unterwegs'**
  String get groupOnRoad;

  /// No description provided for @groupFinance.
  ///
  /// In de, this message translates to:
  /// **'Finanzierung'**
  String get groupFinance;

  /// No description provided for @exFuel.
  ///
  /// In de, this message translates to:
  /// **'Tanken'**
  String get exFuel;

  /// No description provided for @exCharging.
  ///
  /// In de, this message translates to:
  /// **'Strom laden'**
  String get exCharging;

  /// No description provided for @exInsurance.
  ///
  /// In de, this message translates to:
  /// **'Versicherung'**
  String get exInsurance;

  /// No description provided for @exTax.
  ///
  /// In de, this message translates to:
  /// **'Kfz-Steuer'**
  String get exTax;

  /// No description provided for @exRepair.
  ///
  /// In de, this message translates to:
  /// **'Reparatur'**
  String get exRepair;

  /// No description provided for @exInspection.
  ///
  /// In de, this message translates to:
  /// **'Inspektion'**
  String get exInspection;

  /// No description provided for @exParts.
  ///
  /// In de, this message translates to:
  /// **'Ersatzteile'**
  String get exParts;

  /// No description provided for @exTyres.
  ///
  /// In de, this message translates to:
  /// **'Reifen'**
  String get exTyres;

  /// No description provided for @exTuv.
  ///
  /// In de, this message translates to:
  /// **'TÜV/HU'**
  String get exTuv;

  /// No description provided for @exParking.
  ///
  /// In de, this message translates to:
  /// **'Parken'**
  String get exParking;

  /// No description provided for @exToll.
  ///
  /// In de, this message translates to:
  /// **'Maut'**
  String get exToll;

  /// No description provided for @exWash.
  ///
  /// In de, this message translates to:
  /// **'Autowäsche'**
  String get exWash;

  /// No description provided for @exFinancing.
  ///
  /// In de, this message translates to:
  /// **'Finanzierung'**
  String get exFinancing;

  /// No description provided for @exLeasing.
  ///
  /// In de, this message translates to:
  /// **'Leasing'**
  String get exLeasing;

  /// No description provided for @exOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstige Kosten'**
  String get exOther;

  /// No description provided for @account.
  ///
  /// In de, this message translates to:
  /// **'Konto'**
  String get account;

  /// No description provided for @appearance.
  ///
  /// In de, this message translates to:
  /// **'Darstellung'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In de, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In de, this message translates to:
  /// **'Hell'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In de, this message translates to:
  /// **'Dunkel'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In de, this message translates to:
  /// **'Wie Gerät'**
  String get languageSystem;

  /// No description provided for @units.
  ///
  /// In de, this message translates to:
  /// **'Einheiten'**
  String get units;

  /// No description provided for @unitKm.
  ///
  /// In de, this message translates to:
  /// **'Kilometer'**
  String get unitKm;

  /// No description provided for @unitMiles.
  ///
  /// In de, this message translates to:
  /// **'Meilen'**
  String get unitMiles;

  /// No description provided for @currency.
  ///
  /// In de, this message translates to:
  /// **'Währung'**
  String get currency;

  /// No description provided for @notifications.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get notifications;

  /// No description provided for @notifTuv.
  ///
  /// In de, this message translates to:
  /// **'TÜV-Termine'**
  String get notifTuv;

  /// No description provided for @notifMaintenance.
  ///
  /// In de, this message translates to:
  /// **'Wartungen'**
  String get notifMaintenance;

  /// No description provided for @notifPayments.
  ///
  /// In de, this message translates to:
  /// **'Wiederkehrende Zahlungen'**
  String get notifPayments;

  /// No description provided for @notifPendingTrips.
  ///
  /// In de, this message translates to:
  /// **'Unbestätigte Fahrten'**
  String get notifPendingTrips;

  /// No description provided for @notifDenied.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen sind in den Systemeinstellungen ausgeschaltet.'**
  String get notifDenied;

  /// No description provided for @notifEnable.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen erlauben'**
  String get notifEnable;

  /// No description provided for @remSoonTitle.
  ///
  /// In de, this message translates to:
  /// **'{task} steht bevor'**
  String remSoonTitle(String task);

  /// No description provided for @remOverdueTitle.
  ///
  /// In de, this message translates to:
  /// **'{task} ist überfällig'**
  String remOverdueTitle(String task);

  /// No description provided for @remPaymentTitle.
  ///
  /// In de, this message translates to:
  /// **'Zahlung: {task}'**
  String remPaymentTitle(String task);

  /// No description provided for @remPendingTitle.
  ///
  /// In de, this message translates to:
  /// **'Unbestätigte Fahrt'**
  String get remPendingTitle;

  /// No description provided for @privacy.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz'**
  String get privacy;

  /// No description provided for @storeRoutes.
  ///
  /// In de, this message translates to:
  /// **'Streckenverläufe speichern'**
  String get storeRoutes;

  /// No description provided for @storeRoutesBody.
  ///
  /// In de, this message translates to:
  /// **'Aus: GPS-Punkte werden nach jeder Fahrt gelöscht, nur die Strecke bleibt. Verläufe bleiben in jedem Fall auf diesem Gerät.'**
  String get storeRoutesBody;

  /// No description provided for @retention.
  ///
  /// In de, this message translates to:
  /// **'Aufbewahrung der Verläufe'**
  String get retention;

  /// No description provided for @deleteRoutes.
  ///
  /// In de, this message translates to:
  /// **'Standortverlauf löschen'**
  String get deleteRoutes;

  /// No description provided for @deleteRoutesDone.
  ///
  /// In de, this message translates to:
  /// **'Standortverlauf gelöscht'**
  String get deleteRoutesDone;

  /// No description provided for @exportData.
  ///
  /// In de, this message translates to:
  /// **'Meine Daten exportieren'**
  String get exportData;

  /// No description provided for @deleteAllData.
  ///
  /// In de, this message translates to:
  /// **'Alle Daten auf diesem Gerät löschen'**
  String get deleteAllData;

  /// No description provided for @deleteAccount.
  ///
  /// In de, this message translates to:
  /// **'Konto löschen'**
  String get deleteAccount;

  /// No description provided for @deleteAccountBody.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto und alle Daten in der Cloud und auf diesem Gerät werden endgültig gelöscht.'**
  String get deleteAccountBody;

  /// No description provided for @legalDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf, rechtlich noch nicht geprüft. Nur auf Deutsch verfügbar.'**
  String get legalDraft;

  /// No description provided for @legal.
  ///
  /// In de, this message translates to:
  /// **'Rechtliches'**
  String get legal;

  /// No description provided for @syncNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt synchronisieren'**
  String get syncNow;

  /// No description provided for @syncOk.
  ///
  /// In de, this message translates to:
  /// **'Synchronisiert: {time}'**
  String syncOk(String time);

  /// No description provided for @syncRunning.
  ///
  /// In de, this message translates to:
  /// **'Synchronisiere …'**
  String get syncRunning;

  /// No description provided for @syncFailed.
  ///
  /// In de, this message translates to:
  /// **'Synchronisierung fehlgeschlagen. Wir versuchen es erneut.'**
  String get syncFailed;

  /// No description provided for @syncNever.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht synchronisiert'**
  String get syncNever;

  /// No description provided for @licenses.
  ///
  /// In de, this message translates to:
  /// **'Open-Source-Lizenzen'**
  String get licenses;

  /// No description provided for @backup.
  ///
  /// In de, this message translates to:
  /// **'Sicherung'**
  String get backup;

  /// No description provided for @backupHint.
  ///
  /// In de, this message translates to:
  /// **'Speichere die Datei außerhalb des Handys, zum Beispiel in Google Drive oder iCloud. Sie ist nicht verschlüsselt und enthält auch Kennzeichen, FIN und die Dokumente der Fahrzeugakte. GPS-Verläufe sind nicht dabei.'**
  String get backupHint;

  /// No description provided for @backupCreate.
  ///
  /// In de, this message translates to:
  /// **'Sicherung erstellen'**
  String get backupCreate;

  /// No description provided for @backupRestore.
  ///
  /// In de, this message translates to:
  /// **'Sicherung wiederherstellen'**
  String get backupRestore;

  /// No description provided for @backupRestoreBody.
  ///
  /// In de, this message translates to:
  /// **'Alle Daten auf diesem Gerät werden durch den Inhalt der Sicherung ersetzt.'**
  String get backupRestoreBody;

  /// No description provided for @backupRestored.
  ///
  /// In de, this message translates to:
  /// **'Sicherung wiederhergestellt'**
  String get backupRestored;

  /// No description provided for @backupInvalid.
  ///
  /// In de, this message translates to:
  /// **'Diese Datei ist keine gültige AutoBuddy-Sicherung. Deine Daten sind unverändert.'**
  String get backupInvalid;

  /// No description provided for @backupNewer.
  ///
  /// In de, this message translates to:
  /// **'Die Sicherung stammt aus einer neueren App-Version. Bitte aktualisiere AutoBuddy.'**
  String get backupNewer;

  /// No description provided for @backupRecording.
  ///
  /// In de, this message translates to:
  /// **'Beende zuerst die laufende Fahrt.'**
  String get backupRecording;

  /// No description provided for @recap.
  ///
  /// In de, this message translates to:
  /// **'Rückblick'**
  String get recap;

  /// No description provided for @recapTeaser.
  ///
  /// In de, this message translates to:
  /// **'Dein Monat und dein Jahr in Zahlen'**
  String get recapTeaser;

  /// No description provided for @recapMonth.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get recapMonth;

  /// No description provided for @recapYear.
  ///
  /// In de, this message translates to:
  /// **'Jahr'**
  String get recapYear;

  /// No description provided for @recapPrevious.
  ///
  /// In de, this message translates to:
  /// **'Früher'**
  String get recapPrevious;

  /// No description provided for @recapNext.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get recapNext;

  /// No description provided for @recapEmpty.
  ///
  /// In de, this message translates to:
  /// **'Für diesen Zeitraum gibt es noch keine Fahrten oder Kosten.'**
  String get recapEmpty;

  /// No description provided for @recapLongest.
  ///
  /// In de, this message translates to:
  /// **'Längste Fahrt'**
  String get recapLongest;

  /// No description provided for @recapWeekday.
  ///
  /// In de, this message translates to:
  /// **'Meiste Kilometer am'**
  String get recapWeekday;

  /// No description provided for @recapConsumption.
  ///
  /// In de, this message translates to:
  /// **'Verbrauch'**
  String get recapConsumption;

  /// No description provided for @recapChange.
  ///
  /// In de, this message translates to:
  /// **'{value} gegenüber dem Zeitraum davor'**
  String recapChange(String value);

  /// No description provided for @recapEarth.
  ///
  /// In de, this message translates to:
  /// **'Das sind {value} % einer Erdumrundung'**
  String recapEarth(String value);

  /// No description provided for @share.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get share;

  /// No description provided for @scanReceipt.
  ///
  /// In de, this message translates to:
  /// **'Beleg scannen'**
  String get scanReceipt;

  /// No description provided for @scanOdometer.
  ///
  /// In de, this message translates to:
  /// **'Tacho fotografieren'**
  String get scanOdometer;

  /// No description provided for @scanCheck.
  ///
  /// In de, this message translates to:
  /// **'Bitte kurz prüfen, ob alles stimmt.'**
  String get scanCheck;

  /// No description provided for @scanNothing.
  ///
  /// In de, this message translates to:
  /// **'Darauf war nichts Passendes zu erkennen. Bitte von Hand eintragen.'**
  String get scanNothing;

  /// No description provided for @autoDetect.
  ///
  /// In de, this message translates to:
  /// **'Fahrten automatisch erkennen'**
  String get autoDetect;

  /// No description provided for @trackingAuto.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get trackingAuto;

  /// No description provided for @autoDetectHow.
  ///
  /// In de, this message translates to:
  /// **'AutoBuddy merkt, wenn du losfährst, und misst die Strecke auch bei geschlossener App. Die ersten paar hundert Meter können fehlen.'**
  String get autoDetectHow;

  /// No description provided for @autoDetectConfirm.
  ///
  /// In de, this message translates to:
  /// **'Erkannte Fahrten zählen erst, wenn du sie bestätigst. Bus, Bahn und fremde Autos lehnst du einfach ab.'**
  String get autoDetectConfirm;

  /// No description provided for @autoDetectPrivacy.
  ///
  /// In de, this message translates to:
  /// **'Dafür braucht die App den Standortzugriff „Immer“. Die Auswertung bleibt auf deinem iPhone. Beim Ausschalten werden noch nicht übernommene Aufzeichnungen gelöscht.'**
  String get autoDetectPrivacy;

  /// No description provided for @autoDetectBattery.
  ///
  /// In de, this message translates to:
  /// **'Das GPS braucht Akku. Es läuft während der Fahrt und kurz zur Prüfung, wenn du dich vom Parkplatz entfernst. Wische die App nicht aus der App-Übersicht, sonst kann die Erkennung aussetzen.'**
  String get autoDetectBattery;

  /// No description provided for @autoDetectReady.
  ///
  /// In de, this message translates to:
  /// **'Erkennung ist aktiv'**
  String get autoDetectReady;

  /// No description provided for @autoDetectNeedsAlways.
  ///
  /// In de, this message translates to:
  /// **'Bitte erlaube in den Einstellungen unter Standort „Immer“ und „Genauer Standort“.'**
  String get autoDetectNeedsAlways;

  /// No description provided for @autoDetectedTitle.
  ///
  /// In de, this message translates to:
  /// **'Fahrt erkannt'**
  String get autoDetectedTitle;

  /// No description provided for @autoDetectedBody.
  ///
  /// In de, this message translates to:
  /// **'War das dein Auto? Öffne AutoBuddy und bestätige die Fahrt.'**
  String get autoDetectedBody;

  /// No description provided for @documents.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeugakte'**
  String get documents;

  /// No description provided for @documentsHint.
  ///
  /// In de, this message translates to:
  /// **'Rechnungen, Serviceheft, Versicherung'**
  String get documentsHint;

  /// No description provided for @documentsCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Dokument} other{{count} Dokumente}}'**
  String documentsCount(int count);

  /// No description provided for @documentsEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Dokumente'**
  String get documentsEmptyTitle;

  /// No description provided for @documentsEmptyBody.
  ///
  /// In de, this message translates to:
  /// **'Lege Rechnungen, Serviceheft oder TÜV-Bericht ab. So hast du alles beisammen, auch für einen späteren Verkauf.'**
  String get documentsEmptyBody;

  /// No description provided for @documentsLocal.
  ///
  /// In de, this message translates to:
  /// **'Dokumente liegen nur auf diesem Gerät. Sie sind in deiner Sicherung enthalten, werden aber nicht mit einem Konto abgeglichen.'**
  String get documentsLocal;

  /// No description provided for @addDocument.
  ///
  /// In de, this message translates to:
  /// **'Dokument hinzufügen'**
  String get addDocument;

  /// No description provided for @editDocument.
  ///
  /// In de, this message translates to:
  /// **'Dokument bearbeiten'**
  String get editDocument;

  /// No description provided for @documentScan.
  ///
  /// In de, this message translates to:
  /// **'Dokument scannen'**
  String get documentScan;

  /// No description provided for @documentFile.
  ///
  /// In de, this message translates to:
  /// **'Datei wählen'**
  String get documentFile;

  /// No description provided for @documentUnsupported.
  ///
  /// In de, this message translates to:
  /// **'Möglich sind PDF, JPG und PNG bis 20 MB.'**
  String get documentUnsupported;

  /// No description provided for @documentMissing.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ist auf diesem Gerät nicht mehr vorhanden.'**
  String get documentMissing;

  /// No description provided for @documentOpen.
  ///
  /// In de, this message translates to:
  /// **'Dokument ansehen'**
  String get documentOpen;

  /// No description provided for @dcInvoice.
  ///
  /// In de, this message translates to:
  /// **'Rechnung'**
  String get dcInvoice;

  /// No description provided for @dcServiceBook.
  ///
  /// In de, this message translates to:
  /// **'Serviceheft'**
  String get dcServiceBook;

  /// No description provided for @dcInspection.
  ///
  /// In de, this message translates to:
  /// **'TÜV-Bericht'**
  String get dcInspection;

  /// No description provided for @dcRegistration.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeugschein'**
  String get dcRegistration;

  /// No description provided for @dcTitle.
  ///
  /// In de, this message translates to:
  /// **'Fahrzeugbrief'**
  String get dcTitle;

  /// No description provided for @dcPurchase.
  ///
  /// In de, this message translates to:
  /// **'Kaufvertrag'**
  String get dcPurchase;

  /// No description provided for @dcWarranty.
  ///
  /// In de, this message translates to:
  /// **'Garantie'**
  String get dcWarranty;

  /// No description provided for @report.
  ///
  /// In de, this message translates to:
  /// **'Verkaufsmappe'**
  String get report;

  /// No description provided for @reportBody.
  ///
  /// In de, this message translates to:
  /// **'Fasst Fahrzeugdaten, Kilometerverlauf, Wartungen und die gewählten Dokumente in einer PDF-Datei zusammen. Du siehst sie, bevor du sie teilst.'**
  String get reportBody;

  /// No description provided for @reportIds.
  ///
  /// In de, this message translates to:
  /// **'Kennzeichen und FIN'**
  String get reportIds;

  /// No description provided for @reportCosts.
  ///
  /// In de, this message translates to:
  /// **'Werkstattkosten mit Beträgen'**
  String get reportCosts;

  /// No description provided for @reportNotes.
  ///
  /// In de, this message translates to:
  /// **'Notizen zu Wartungen und Kosten'**
  String get reportNotes;

  /// No description provided for @reportDocuments.
  ///
  /// In de, this message translates to:
  /// **'Dokumente anhängen'**
  String get reportDocuments;

  /// No description provided for @reportPrivacy.
  ///
  /// In de, this message translates to:
  /// **'Auf Rechnungen stehen oft Name und Anschrift. Sieh die Mappe durch, bevor du sie weitergibst.'**
  String get reportPrivacy;

  /// No description provided for @reportCreate.
  ///
  /// In de, this message translates to:
  /// **'PDF erstellen'**
  String get reportCreate;

  /// No description provided for @reportSeparate.
  ///
  /// In de, this message translates to:
  /// **'Nicht einfügbare PDF-Dateien werden einzeln geteilt.'**
  String get reportSeparate;

  /// No description provided for @reportMileage.
  ///
  /// In de, this message translates to:
  /// **'Kilometerverlauf'**
  String get reportMileage;

  /// No description provided for @reportAttachments.
  ///
  /// In de, this message translates to:
  /// **'Anhang'**
  String get reportAttachments;

  /// No description provided for @reportDisclaimer.
  ///
  /// In de, this message translates to:
  /// **'Erstellt mit AutoBuddy am {date}. Alle Angaben beruhen auf eigenen Eintragungen und wurden nicht geprüft.'**
  String reportDisclaimer(String date);

  /// No description provided for @signOutDocuments.
  ///
  /// In de, this message translates to:
  /// **'Achtung: Die Fahrzeugakte ({documents}) liegt nur auf diesem Gerät und geht beim Abmelden verloren. Erstelle vorher eine Sicherung.'**
  String signOutDocuments(String documents);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'it',
    'tr',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
