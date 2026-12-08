# Paper & Pine Bookstore

A Flutter bookstore prototype backed by Firebase Authentication and Cloud
Firestore Standard edition.

## Features

- Email/password registration and sign-in, password reset, and sign-out.
- Firestore book catalog with title/author/genre search, genre filters,
  bestseller/new-arrival shelves, and price/popularity/release-date sorting.
- Book detail pages with ratings, reviews, and review likes.
- Per-user profile, shipping address, demo payment preference, cart, wishlist,
  and order history.
- Demo checkout creates an order and clears the cart. It does not collect card
  details, charge money, or contact a payment provider.
- Admin tools for book listings, order status updates, and application-level
  customer account suspension.

## Firebase setup

The app is configured for the Firebase project in `lib/firebase_options.dart`.
In Firebase Console:

1. Enable **Email/Password** under Authentication > Sign-in method.
2. Ensure the project has the Standard Firestore `(default)` database.
3. Sign in once using the app to create your profile. In Firestore, set
   `users/{your-uid}.role` to `admin` to enable the Admin tab. Keep
   `accountDisabled` set to `false`; client-side profile updates cannot change
   the role. Existing profile documents created before this version need
   `accountDisabled: false` added once in the Firebase Console.
4. Deploy the rules and indexes from the repository root:

   ```sh
   firebase deploy --project book-store-flutter-application --only firestore:rules,firestore:indexes
   ```

5. Add book documents through the Admin tab. The catalog is empty until an
   administrator adds listings.

Install packages and run the app with:

```sh
flutter pub get
flutter run
```

The account directory can suspend/reactivate access inside this app. It does
not disable a Firebase Authentication identity; that requires a trusted
Firebase Admin SDK backend. The order total is client-computed and intended
only for this demo checkout. Do not use it to collect real payments or fulfill
paid orders without adding a trusted server-side order/payment flow.
