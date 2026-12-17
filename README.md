# MealBox

MealBox is a Flutter app for ordering meals from local kitchens. A customer can buy one meal, seven daily meals or thirty daily meals. Kitchens publish plans and manage deliveries. An administrator verifies kitchen applications. The same app shows the tools available to each account.

Use the Flutter project in this directory. The nested flutter_application_1 directory is a separate starter project.

## Try the demo

Use Flutter stable with Android tooling and JDK 17. The demo starts without Firebase configuration or payment credentials.

```powershell
flutter pub get
flutter run
```

For an APK, run `flutter build apk --debug --dart-define=MEALBOX_MODE=demo`. The output is `build/app/outputs/flutter-apk/app-debug.apk`. CI also builds a debug APK for each passing branch run.

1. Search for “thali”, tap the heart and open Saved.
2. Choose View meal, enter a fictional delivery address and place a demo order.
3. Open Orders to pause or resume a plan.
4. Open Account → Kitchen dashboard to advance a delivery through the four stages. Demo time is accelerated. For a quick review test, choose a one-time meal and mark it delivered.
5. Try List your kitchen and Kitchen approvals under Account. These demo screens share the same local sample data.

Demo orders, reviews and kitchen changes reset on restart. Sample names, ratings and illustrations are fictional. Demo mode does not send an OTP, create a Firebase session or take a payment.

## Test Android sign-in on Spark

For a no-SMS check, use a dedicated Android emulator and a Firebase project used only for development. A configured test number creates a real Auth user. Never give it admin or kitchen privileges. The debug-only `phoneTest` path stops after Firebase sign-in. It does not write a profile or start checkout.

1. Check that [the registered Android app](https://console.firebase.google.com/project/mealbox-e52f1/settings/general) belongs to your development project and uses `com.example.mealbox`. Register the SHA-1 and SHA-256 fingerprints from your own debug signing certificate. If needed, build the demo once to create the local debug keystore. The usual Windows command is `keytool -list -v -alias androiddebugkey -keystore "$HOME/.android/debug.keystore" -storepass android`.
2. Open [Authentication → Sign-in method](https://console.firebase.google.com/project/mealbox-e52f1/authentication/providers). Enable Phone after reviewing Google's terms. Under **Phone numbers for testing**, register a fictional US number in the reserved 555-0100 through 555-0199 range with a valid area code and a private random six-digit code. Save both settings. Keep the pair out of screenshots, source, logs and chat.
3. Start an Android Studio virtual device with Google Play. In PowerShell, use the following commands from the repository root with the Firebase CLI and Flutter installed.

```powershell
firebase login
.\tool\start-phone-test.ps1
```

The script checks an existing ignored Android config or retrieves it from Firebase. It refuses the wrong project, app ID or package name. Use `-PrepareOnly` to stop before launching Flutter. If you already have the matching config in place, the direct command is `flutter run --debug --dart-define=MEALBOX_MODE=phoneTest`.

4. Enter the ten national digits. Try an incorrect code first, then the configured code. Look for **Firebase sign-in verified**, check the user in Authentication and sign out. Remove the test number and test user when finished. If the project enforces App Check and the emulator cannot attest, use a registered device and supported distribution channel. Keep enforcement enabled.

This check does not verify carrier delivery. Real verification SMS and deploying Cloud Functions require Blaze. For real SMS, use the live build on a phone, a consented +91 number and an SMS policy allowing India. Confirm app verification and Firestore rules before using real customer data.

## Configure a separate staging project

The live build targets Android and iOS. Stage the full flow in a non-production Firebase project first. Each command below takes an explicit project ID because the repository already contains a Firebase project alias.

1. Enable phone sign-in, Firestore, Cloud Functions, Secret Manager and Storage in the intended Firebase project. Register the actual Android application ID and signing fingerprints. For iOS, configure the bundle ID, APNs and URL scheme for phone auth. The Android scaffold currently uses com.example.mealbox. Choose your release identifier before registering a production app.
2. Put the matching native Android config in `android/app/google-services.json`. For iOS, add the matching `GoogleService-Info.plist` to the Runner target with Xcode. The native SDK initializes from these files. Generated Dart options are unnecessary. Never commit service account keys, signing material or gateway secrets.
3. Configure App Check for Play Integrity and Apple App Attest with DeviceCheck fallback. Use a signed build distributed through the intended test channel. Callables require a valid App Check token. Monitor and enable enforcement for Firestore and Storage in the Firebase console before launch. Set an SMS region policy, quotas and billing alerts.
4. Review existing records against [the security and data notes](SECURITY.md) before changing rules. Back up an existing database. Use Node 22, Firebase CLI, a billing-enabled project and a least-privileged deploy identity. Configure Razorpay **test** credentials at the prompts. Never paste secret values into source or command arguments.

```powershell
$project = "YOUR_STAGING_PROJECT_ID"
npm --prefix functions ci
firebase functions:secrets:set RAZORPAY_KEY_ID --project $project
firebase functions:secrets:set RAZORPAY_KEY_SECRET --project $project
firebase functions:secrets:set RAZORPAY_WEBHOOK_SECRET --project $project
firebase deploy --only "firestore:rules,firestore:indexes,storage,functions" --project $project
```

5. Keep staging isolated from real orders. The default server setting `RAZORPAY_MODE=test` accepts only test key IDs. The live Flutter build can use this staging backend. Test orders create staging subscriptions. Never share these with production. The server rejects pending orders that lack a mode or belong to another mode. Reconcile older pending orders before rollout. A separate production deployment needs `RAZORPAY_MODE=live` in its project-specific Functions environment file, matching live keys and a separate webhook secret.
6. Configure automatic payment capture and the `payment.captured` event in Razorpay. Use the deployed razorpayWebhook URL printed by the CLI and the same dedicated webhook secret. Callables run in asia-south1. The endpoint verifies the original raw body. Test the payment callback and webhook independently, including a closed app during checkout.
7. For Android release signing, create the ignored `android/key.properties` file with storeFile, storePassword, keyAlias and keyPassword. Store the keystore outside the checkout. The Gradle file does not fall back to a debug key for releases. Use `flutter build appbundle --release --dart-define=MEALBOX_MODE=live` for an Android test track. The corresponding iOS command is `flutter build ipa --release --dart-define=MEALBOX_MODE=live`. A live initialization failure never switches to demo.
8. Sign in once with a dedicated staff phone so an active profile exists. Verify that person's UID independently in Firebase Authentication. From a trusted operator machine with Application Default Credentials, run the following once and sign in again. The script is privileged. Keep operator credentials off user devices.

```powershell
node functions/grant-admin.cjs $project "VERIFIED_STAFF_UID" --grant-admin
```

9. Use a separate customer phone to submit the kitchen name and public service area. Verify the business independently before the administrator taps Approve. Sign the kitchen account out and back in, then publish a plan. Use another customer for a test purchase. Check the amount, first delivery date, entitlement and notifications from both roles.

## Tests

```powershell
flutter pub get
dart analyze lib test
flutter test
npm --prefix functions ci
npm --prefix functions test
firebase emulators:exec --project demo-mealbox --only "auth,firestore,storage" "node --test functions/test/phone.cjs functions/test/rules.cjs functions/test/service.cjs functions/test/storage.cjs"
```

Emulator tests require Java 21. The Auth emulator supplies a local code. The test submits wrong and correct codes, then uses the issued ID token against Firestore rules. Payment tests use simulated responses and race a signed webhook against a client confirmation. No test performs a real debit.

## What the first version covers

- Search by meal, kitchen or area, filter by diet and duration, compare approximate per-meal prices and see the exact total before purchase.
- Saved meals, in-app notifications, paid order history, pause and resume between deliveries and one review per completed order.
- Delivery starts the following day in India. A plan covers consecutive daily deliveries of one listing. Each completed delivery consumes one credit. Pausing preserves unused credits. No automatic renewal.
- The provider sets a whole-rupee total inclusive of delivery. The kitchen can hide a plan to prevent new orders. Existing paid orders retain their original price and title.
- Area search is text-based. Confirm delivery coverage with your kitchens before accepting real orders. Address validation does not enforce a map radius. This build does not automate refunds, provider payouts, courier assignment, push notifications or disputes. Use the gateway dashboard and a documented support process for reconciliation. Complete physical device, security and operational reviews before accepting live payments.
