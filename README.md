# Paper & Pine Bookstore

Paper & Pine is a Flutter bookstore application prototype built as an eProject submission. It uses Firebase Authentication and Cloud Firestore to provide a small but complete bookstore flow: browsing a catalog, saving books, placing a demo order, tracking order status, and managing catalog/orders/accounts from an admin workspace.

The Flutter app lives in [`bookstore_app/`](./bookstore_app/). The existing app-specific setup notes are in [`bookstore_app/README.md`](./bookstore_app/README.md).

## Documentation

All project documentation, submission artifacts, screenshots, and the demo video are under [`docs/`](./docs/). The eProject template files and student guide are bundled inside [`docs/App_BookStore.zip`](./docs/App_BookStore.zip) rather than duplicated at the repository root.

| Path | Description |
| --- | --- |
| [`docs/eProject Submission.xlsx`](./docs/eProject%20Submission.xlsx) | eProject submission spreadsheet (centre/batch/date/team/enrollment/student/course/semester fields). |
| [`docs/App_BookStore.zip`](./docs/App_BookStore.zip) | Packaged eProject submission bundle. Its contents include the project specification (`App-BookStore.doc`), feedback form, status report, and student process guide. |
| [`docs/diagrams/`](./docs/diagrams/README.md) | Mermaid architecture diagrams: DFDs, flowcharts, process diagrams, and database design. |
| [`docs/screenshots/`](./docs/screenshots/) | App screenshots split into [`admin_side/`](./docs/screenshots/admin_side/) and [`customer_side/`](./docs/screenshots/customer_side/). |
| [`docs/video/video_showcasing_the_application.mp4`](./docs/video/video_showcasing_the_application.mp4) | Full walkthrough video of the application. |
| [`docs/login_credentials.txt`](./docs/login_credentials.txt) | Demo admin and customer account credentials for evaluation. |

### Architecture diagrams

The [`docs/diagrams/`](./docs/diagrams/README.md) folder contains Mermaid diagrams for the system:

| Document | Contents |
| --- | --- |
| [Data Flow Diagrams](./docs/diagrams/dfd.md) | Level 0 context diagram and Level 1 process/data-store diagram. |
| [Flowcharts](./docs/diagrams/flowcharts.md) | Authentication, shopping/checkout, review, and admin workflows. |
| [Process Diagrams](./docs/diagrams/process-diagrams.md) | Sequence diagrams for registration, sign-in, cart, checkout, reviews, and admin actions. |
| [Database Design](./docs/diagrams/database-design.md) | Firestore document model, ER diagram, field dictionary, relationships, and access rules. |

### Screenshots

- [Customer-side screenshots](./docs/screenshots/customer_side/) — browsing, book details, cart, wishlist, orders, and profile.
- [Admin-side screenshots](./docs/screenshots/admin_side/) — book, order, and account management screens.

### Demo video

[Watch the application walkthrough](./docs/video/video_showcasing_the_application.mp4).

### Demo credentials

The demo admin and customer accounts are documented in [`docs/login_credentials.txt`](./docs/login_credentials.txt). These credentials are for local/eProject evaluation only; do not reuse them in production or publish them in a public repository.

## Technologies Used

- **Flutter / Dart** — cross-platform UI framework (`sdk: ^3.12.2`, Material 3 UI).
- **Firebase Core** (`firebase_core`) — Firebase initialization.
- **Firebase Authentication** (`firebase_auth`) — email/password registration, sign-in, password reset, sign-out.
- **Cloud Firestore** (`cloud_firestore`) — real-time catalog, profiles, cart, wishlist, orders, and reviews.
- **Firebase CLI / FlutterFire config** — project configuration (`firebase.json`, `lib/firebase_options.dart`).
- **Firestore Security Rules & Index config** — access control and query/index configuration (`firestore.rules`, `firestore.indexes.json`).
- **Android / iOS platform scaffolding** — Flutter platform runners (Firebase options are configured for Android and iOS).
- **flutter_lints** — static analysis/lint rules.
- **flutter_test** — unit/widget test support (includes a `Book.matches` test).

## Features

### Customer features

- **Authentication**
  - Create account with name, email, and password.
  - Sign in with email/password.
  - Send password reset email.
  - Sign out.
- **Book discovery**
  - Browse the book catalog from Firestore.
  - Search by title, author, or genre.
  - Filter by genre and author.
  - Shelves for **All books**, **Bestsellers**, and **New arrivals**.
  - Sort by popularity, price (low/high), or newest release.
- **Book details & social proof**
  - View cover, description, genre, author, and price.
  - Add a rating (1–5 stars) and text review.
  - View average rating and review count.
  - Like/unlike reviews.
- **Wishlist**
  - Add/remove books from wishlist.
  - View saved books in a dedicated Wishlist tab.
- **Cart & checkout**
  - Add books to cart.
  - Increase/decrease quantity (cart quantity is capped at 99).
  - Remove items or unavailable cart entries.
  - Place a **demo order** (no real payment collection).
- **Orders**
  - View order history.
  - See order status labels/descriptions (pending, processing, shipped, delivered, cancelled).
- **Profile**
  - Store/edit display name, phone, shipping address, and demo payment preference.
  - Account-disabled users are blocked from using the app until re-enabled.

### Admin features

- **Book management** — add, edit, and delete catalog books.
- **Order management** — view all orders and update delivery/order status.
- **Account directory** — view user profiles and disable/re-enable app access (application-level flag; does not disable the Firebase Auth identity).

## How the Project Works

### 1. App startup and authentication gate

- [`bookstore_app/lib/main.dart`](./bookstore_app/lib/main.dart) initializes Flutter bindings and Firebase (`DefaultFirebaseOptions.currentPlatform`), then runs `BookstoreApp`.
- `BookstoreApp` configures the Material 3 theme (Paper & Pine green/cream palette) and sets `AuthGate` as the home screen.
- `AuthGate` listens to `FirebaseAuth.instance.authStateChanges()`:
  - no user -> shows [`AuthScreen`](./bookstore_app/lib/screens/auth_screen.dart)
  - signed-in user -> shows [`StoreScreen`](./bookstore_app/lib/screens/store_screen.dart)

### 2. Authentication flow

- [`auth_screen.dart`](./bookstore_app/lib/screens/auth_screen.dart) handles sign-in and account creation with `FirebaseAuth`.
- On account creation, it optionally updates the Firebase display name and ensures a Firestore profile document exists through `StoreService.ensureProfile`.
- Password reset uses Firebase's `sendPasswordResetEmail`.
- Common auth errors are mapped to user-friendly messages.

### 3. Main store shell

- [`store_screen.dart`](./bookstore_app/lib/screens/store_screen.dart) is the main authenticated shell.
- It uses an `IndexedStack` + `NavigationBar` for tabs: Discover, Wishlist, Cart, Orders, Profile, and Admin (admin tab shown only when `users/{uid}.role == 'admin'`).
- The screen composes behavior via mixins/part files:
  - [`discover_screen.dart`](./bookstore_app/lib/screens/discover_screen.dart)
  - [`wishlist_screen.dart`](./bookstore_app/lib/screens/wishlist_screen.dart)
  - [`cart_screen.dart`](./bookstore_app/lib/screens/cart_screen.dart)
  - [`orders_screen.dart`](./bookstore_app/lib/screens/orders_screen.dart)
  - [`profile_screen.dart`](./bookstore_app/lib/screens/profile_screen.dart)
  - [`admin_screen.dart`](./bookstore_app/lib/screens/admin_screen.dart)
- Before showing the store, it ensures the user's profile exists and watches profile state. If `accountDisabled` is true, access is blocked and the user can sign out.

### 4. Data/service layer

- [`store_service.dart`](./bookstore_app/lib/services/store_service.dart) centralizes Firestore/Firebase operations.
- It exposes stream-based watchers for reactive UI updates (`watchBooks`, `watchProfile`, `watchCart`, `watchWishlist`, `watchReviews`, `watchUserOrders`, `watchAllOrders`, `watchUsers`).
- Cart quantity updates use a Firestore transaction (`addToCart`) to safely increment quantity and enforce the max-99 limit.
- Demo checkout (`placeDemoOrder`) validates cart items against current book data, computes a client-side total, creates an `orders` document, and deletes cart items in a batch write.

### 5. Data model

- [`book.dart`](./bookstore_app/lib/models/book.dart) defines the `Book` model.
- It maps Firestore documents to Dart objects (`fromFirestore`) and serializes books back to Firestore (`toFirestore`).
- It also contains local search matching logic (`matches`) used by the Discover filters.

### 6. Firestore collections

The app/rules are organized around these collections:

| Collection | Purpose |
| --- | --- |
| `books` | Catalog listings (title, author, genre, description, cover URL, price, popularity, release date, bestseller/new-arrival flags). |
| `users/{uid}` | User profile (identity/display info, shipping address, demo payment label, role, accountDisabled). |
| `users/{uid}/cart/{bookId}` | Cart items with `bookId` and `quantity`. |
| `users/{uid}/wishlist/{bookId}` | Wishlist items with `bookId` and `createdAt`. |
| `orders/{orderId}` | Demo orders with user, items snapshot, total, shipping address, status, and timestamps. |
| `reviews/{reviewId}` | Book reviews with rating, comment, likes, and timestamps. |

### 7. Security rules (important behavior)

[`bookstore_app/firestore.rules`](./bookstore_app/firestore.rules) enforces the main access model:

- **Books**: public read; create/update/delete only by active admin.
- **Users**: users can read/create their own profile; users may update only profile fields (`displayName`, `phone`, `shippingAddress`, `demoPaymentLabel`); admins may only toggle `accountDisabled`.
- **Cart/Wishlist**: only the active signed-in owner can read/write their own cart/wishlist.
- **Orders**: active users can create their own pending demo orders; users can read their own orders; admins can read all orders and update only order status.
- **Reviews**: public read; active users can create reviews; authors can edit rating/comment; signed-in users can like/unlike (likes array toggle rules).
- Default deny for unmatched paths.

## Project Structure

```text
.
├── docs/                          # Documentation and submission artifacts
│   ├── diagrams/                  # Mermaid DFDs, flowcharts, process diagrams, DB design
│   ├── screenshots/
│   │   ├── admin_side/            # Admin workflow screenshots
│   │   └── customer_side/         # Customer workflow screenshots
│   ├── video/
│   │   └── video_showcasing_the_application.mp4
│   ├── App_BookStore.zip
│   ├── eProject Submission.xlsx
│   └── login_credentials.txt      # Demo account credentials
└── bookstore_app/                 # Flutter application
    ├── README.md                  # App-level Firebase/run notes
    ├── pubspec.yaml
    ├── firebase.json
    ├── firestore.rules
    ├── firestore.indexes.json
    ├── lib/
    │   ├── main.dart              # App entry, theme, auth gate
    │   ├── firebase_options.dart  # Generated FlutterFire options
    │   ├── models/
    │   │   └── book.dart          # Book model + Firestore mapping/search
    │   ├── services/
    │   │   └── store_service.dart # Firestore/Auth-facing data operations
    │   └── screens/
    │       ├── auth_screen.dart   # Sign in / sign up / reset password
    │       ├── store_screen.dart  # Main shell + shared widgets/details
    │       ├── discover_screen.dart
    │       ├── wishlist_screen.dart
    │       ├── cart_screen.dart
    │       ├── orders_screen.dart
    │       ├── profile_screen.dart
    │       └── admin_screen.dart
    └── test/
        └── widget_test.dart       # Book.matches unit test
```

## Setup and Run

### Prerequisites

- Flutter SDK compatible with Dart `^3.12.2`
- A Firebase project configured for this app
- Firebase CLI (for deploying rules/indexes)

### Firebase setup

1. Enable **Email/Password** in Firebase Console > Authentication > Sign-in method.
2. Ensure the project has a Standard Firestore `(default)` database.
3. Configure platform Firebase options (this repo already includes [`bookstore_app/lib/firebase_options.dart`](./bookstore_app/lib/firebase_options.dart) for the configured project).
4. Deploy Firestore rules and indexes from `bookstore_app/`:

   ```sh
   cd bookstore_app
   firebase deploy --project book-store-flutter-application --only firestore:rules,firestore:indexes
   ```

5. Run the app and sign in once to create your user profile document.
6. In Firestore Console, set `users/{your-uid}.role` to `admin` to enable the Admin tab. Keep `accountDisabled` as `false`.

### Run the app

```sh
cd bookstore_app
flutter pub get
flutter run
```

## Testing

From `bookstore_app/`:

```sh
flutter test
flutter analyze
```

The included test verifies case-insensitive book matching by title, author, and genre.

## Notes / Limitations

- Checkout is a **demo flow only**: it creates an order record and clears the cart, but does not collect card details, charge money, or contact a payment provider.
- Order totals are computed on the client and are intended for prototype/demo use only.
- Disabling an account in the Admin tab blocks access inside this app; it does **not** disable the Firebase Authentication identity (that requires a trusted Admin SDK backend).
- Firebase platform options in this repo are configured for Android and iOS.
- The catalog starts empty until an admin adds books.
- `docs/login_credentials.txt` contains plaintext demo passwords. Remove or rotate them before publishing the repository publicly.
