# MealBox — Customer App (Scaffold)

This is the initial scaffold for the MealBox customer app, generated from the
PRD / SDD / DDD / SAD. It implements the **Phone OTP login flow end-to-end**
and a home placeholder screen, wired up correctly to Firebase so you have a
real, running app to build on.

## What's included

```
lib/
├── main.dart                      # App entrypoint, Firebase init
├── firebase_options.dart          # PLACEHOLDER - regenerate via flutterfire configure
├── config/
│   ├── app_router.dart            # go_router setup, reacts to auth state
│   └── firestore_paths.dart       # collection name constants
├── core/
│   ├── providers.dart             # Riverpod DI wiring
│   └── result.dart                # Result<T>/AppFailure - consistent error handling
├── models/                        # UserModel, ProviderModel, MealPlanModel,
│                                   # OrderModel, SubscriptionModel, PaymentModel
├── repositories/
│   └── user_repository.dart       # Firestore access for `users` - UI never
│                                   # talks to Firestore directly
├── services/
│   └── auth_service.dart          # Firebase Phone Auth wrapper
└── features/
    ├── auth/                      # splash, phone entry, OTP verification
    └── home/                      # placeholder post-login screen

firebase/
├── firestore.rules                # Full RBAC rules from the SAD
├── firestore.indexes.json         # Composite indexes from the DDD
└── storage.rules                  # File upload rules from the SAD
```

## Setup steps

1. **Install Flutter** (if you haven't): https://docs.flutter.dev/get-started/install

2. **Create the Firebase project** at https://console.firebase.google.com
   - Enable **Authentication → Phone**
   - Enable **Cloud Firestore** (start in production mode — the rules file handles security)
   - Enable **Cloud Storage**

3. **Generate real Firebase config** (replaces the placeholder file):
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   This overwrites `lib/firebase_options.dart` with your real project's keys
   and registers Android/iOS apps for you.

4. **Get packages and run:**
   ```bash
   flutter pub get
   flutter run
   ```

5. **Deploy the Firestore/Storage rules** (needs the Firebase CLI):
   ```bash
   npm install -g firebase-tools
   firebase login
   firebase use --add        # select your project
   firebase deploy --only firestore:rules,firestore:indexes,storage
   ```

## Important: role-based access via custom claims

The Firestore rules check `request.auth.token.role` and
`request.auth.token.providerId` — these are **custom claims**, not Firestore
fields. A brand-new user has no claims, so today every signed-up user can
only act as a customer. Setting `role: provider/admin` and `providerId` has
to happen through a **Cloud Function** (e.g. triggered on provider
verification) using the Admin SDK's `setCustomUserClaims`. This is
intentional — per the SAD, authorization must never be decided by a
client-writable Firestore field. We haven't built that Cloud Function yet;
it's the natural next step once you're ready to build the provider side.

## What's deliberately NOT here yet

Per the SAD, these must go through Cloud Functions (not the Flutter app) and
haven't been built yet:
- Payment verification (Razorpay signature check)
- Order status transitions / subscription activation
- Setting user roles / provider verification

The Firestore rules already lock these collections down (`allow write: if
false` for client writes) so the app is safe to run today even before those
functions exist — customers just won't be able to complete a real order yet.

## Suggested next steps

1. Run this scaffold, confirm OTP login works end-to-end on a real device
2. Build provider discovery UI (browse/search providers + meal plans — pure reads, no Cloud Functions needed)
3. Then build the Cloud Functions for order creation + payment verification
