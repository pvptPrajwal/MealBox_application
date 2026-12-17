# MealBox security and deployment notes

## Boundaries

- The default demo uses in-memory fixtures only. The demo role screens share local state. Every live privileged operation must succeed in a Firebase callable before the UI treats it as complete.
- Live sessions use Firebase phone authentication. The rules bind first profile creation to the verified phone claim, require the initial customer role, and limit subsequent updates to contact fields. Access to marketplace data requires an active profile. Role checks use signed custom claims. The profile role field is informational only.
- Callable functions require App Check and authenticated phone accounts. An individual customer's request count is bounded in a Firestore transaction per operation. This is separate from Firebase SMS limits. Monitor billing and configure service quotas, abuse alerts and App Check enforcement separately.
- The Admin SDK bypasses rules. Service methods verify claims and resource ownership, use fixed paths with validated document IDs, allowlist inputs, and apply transaction checks at state transitions. Disable staff access by suspending the user profile, removing claims, disabling the auth user and revoking refresh tokens. Existing ID tokens may outlive a claims change.
- The Android manifest disables cleartext HTTP and system backup. Live Firestore disk persistence is disabled. Firebase Auth manages its own session. Keep OS-level device protection enabled. Treat phone numbers, addresses, staff credentials and exports as private.
- Only a verified provider with a matching providerId can update its menu and advance its own paid orders. An operator should verify each kitchen before granting access. The current approval UI shows applicant ID, business name and service area. It does not validate real-world documentation. No client can grant itself a role.
- Direct client creation of orders, payments, subscriptions, notifications, reviews and public kitchen listings is denied. Customers can save under their own profile and mark their own notifications read. Reviews are written once after fulfillment. Review content is readable by authenticated active users. Do not include personal data in comments.
- Document uploads are closed until a private verification and scanning workflow exists. Storage rules limit image size and MIME type. These checks do not inspect the file contents. Meal cards use bundled illustrations. Do not enable untrusted media rendering without file validation and re-encoding.

## Payments and delivery

1. startCheckout reserves a user-scoped request key. Firestore supplies the plan, kitchen, duration and amount in whole INR. The server uses integer paise for the gateway. A changed amount is rejected. Only a public key ID reaches checkout.
2. verifyCheckout checks ownership and an HMAC over the stored gateway order ID and returned payment ID. The raw-body webhook uses a distinct webhook secret. Each route fetches the payment from Razorpay and checks its identity, capture state, currency, full amount and absence of refunds.
3. A transaction creates a unique payment record, marks the order paid and activates the entitlement once. Repeated callbacks and webhook races reuse the committed result. The app never sends card details to MealBox. Keep webhook retries enabled and monitor failed deliveries.
4. The provider advances a paid delivery from pending through accepted, preparing, outForDelivery and delivered. After each delivery the next one is due the next India calendar day. A weekly or monthly plan stores one parent order and one subscription summary. Pausing is allowed between deliveries. Resuming schedules the next day without consuming a credit.
5. Review pending or abandoned checkouts against the gateway before requesting payment again. If a worker stops between reservation and creating or saving a gateway order, operations must reconcile the draft. A new checkout screen creates a new request key. Never activate subscriptions by hand based on a screenshot. Refunds or chargebacks after capture require manual reconciliation of remaining meals and the payment ledger.

## Existing data

Back up and inspect existing records in a staging copy. Deploying these rules changes client access. There is no automatic migration or production deploy in this branch.

- Review legacy users against Firebase Auth UIDs, phone numbers, staff claims and active status.
- A provider listing must contain only public business fields. Do not publish legacy owner names, private addresses, phone numbers, email addresses or verification data. Only sanitized records should have publicListing set to true and status set to verified. Keep private owner mappings under applications. New approvals create this projection automatically.
- Only publish plans after validating providerId, title, description, mealType, duration, integer INR price, bundled image index 0–5 and the available and deliveryIncluded booleans. A daily listing is a single meal. Check older order documents before importing them. The customer view orders by createdAt and uses server-owned paid, count, remainingMeals and status fields.
- Legacy top-level favorites, provider edits, support writes and app settings are restricted by the new rules. Migrate needed favorites to users/{uid}/saved/{planId} with an administrative script after checking their owners.
- Review retention for delivery addresses, incomplete orders, application details and transaction records. Apply access limits, backup and recovery procedures before onboarding real users. The app has no background data deletion policy.

## Release checks

Use isolated staging credentials and signed builds. Test real OTP delivery and recovery, denied App Check requests, suspended accounts, cross-account queries, menus, payment retries, refunds and out-of-order events. Test both normal verification and an interrupted checkout with webhook recovery. Validate Firestore indexes and Storage rules in the target project. Check monitoring for privacy leaks. Review dependencies and update them before production use. Automated checks do not replace device testing or an independent security review.

## References

- [Firebase callable App Check](https://firebase.google.com/docs/app-check/cloud-functions)
- [Firestore field validation](https://firebase.google.com/docs/firestore/security/rules-fields)
- [Firebase custom claims](https://firebase.google.com/docs/auth/admin/custom-claims)
- [Razorpay Flutter integration](https://razorpay.com/docs/payments/payment-gateway/flutter-integration/standard/integration-steps/)
- [Razorpay webhook verification](https://razorpay.com/docs/webhooks/validate-test/)
