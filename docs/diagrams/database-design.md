# Database Design and Structure

[Back to diagram index](./README.md)

Paper & Pine uses **Cloud Firestore**, a NoSQL document database. There are no tables, joins, or foreign-key constraints at the database level. Instead, the app and `firestore.rules` define the document shapes, and related records are linked by IDs stored as fields or by subcollection paths.

## Collection hierarchy

```text
books/{bookId}

users/{uid}
users/{uid}/cart/{bookId}
users/{uid}/wishlist/{bookId}

orders/{orderId}

reviews/{reviewId}
```

## Conceptual ER diagram

`CART_ITEMS` and `WISHLIST_ITEMS` are logical entities stored under a user document. Order items are embedded maps inside each order document, not a separate collection.

```mermaid
erDiagram
    USERS {
        string uid PK
        string email
        string displayName
        string phone
        map shippingAddress
        string demoPaymentLabel
        string role
        bool accountDisabled
        timestamp createdAt
    }

    BOOKS {
        string id PK
        string title
        string author
        string genre
        string description
        string coverUrl
        number price
        int popularity
        timestamp releaseDate
        bool isBestseller
        bool isNewArrival
        timestamp createdAt
    }

    CART_ITEMS {
        string bookId PK
        int quantity
    }

    WISHLIST_ITEMS {
        string bookId PK
        timestamp createdAt
    }

    ORDERS {
        string id PK
        string userId FK
        array items
        number total
        string paymentMethod
        map shippingAddress
        string status
        timestamp createdAt
    }

    REVIEWS {
        string id PK
        string bookId FK
        string userId FK
        int rating
        string comment
        array likes
        timestamp createdAt
    }

    USERS ||--o{ ORDERS : places
    USERS ||--o{ REVIEWS : writes
    BOOKS ||--o{ REVIEWS : receives
    USERS ||--o{ CART_ITEMS : owns
    USERS ||--o{ WISHLIST_ITEMS : owns
    BOOKS ||--o{ CART_ITEMS : referenced_by
    BOOKS ||--o{ WISHLIST_ITEMS : referenced_by
    ORDERS }o--o{ BOOKS : "snapshots items"
```

## Relationship summary

| Relationship | Cardinality | Link |
| --- | --- | --- |
| User → Orders | 1 : N | `orders.userId == users.uid` |
| User → Reviews | 1 : N | `reviews.userId == users.uid` |
| Book → Reviews | 1 : N | `reviews.bookId == books.id` |
| User → Cart items | 1 : N | `users/{uid}/cart/{bookId}` |
| User → Wishlist items | 1 : N | `users/{uid}/wishlist/{bookId}` |
| Order → Books | N : M (snapshot) | `orders.items[].bookId`, with embedded title/author/price/quantity |
| Cart/Wishlist → Books | N : 1 (reference) | Stored book document ID |

## Field dictionary

### `books/{bookId}`

| Field | Type | Constraints / notes |
| --- | --- | --- |
| `title` | string | Required; 1–200 characters. |
| `author` | string | Required; 1–200 characters. |
| `genre` | string | Up to 100 characters; used for filtering. |
| `description` | string | Up to 5,000 characters. |
| `coverUrl` | string | Up to 2,048 characters; optional image URL. |
| `price` | number | 0–1,000,000. |
| `popularity` | integer | Non-negative; used for the default sort. |
| `releaseDate` | timestamp | Used by the "newest release" sort. |
| `isBestseller` | boolean | Drives the Bestsellers shelf/badge. |
| `isNewArrival` | boolean | Drives the New arrivals shelf/badge. |
| `createdAt` | timestamp | Server timestamp; must not change on update. |

### `users/{uid}`

| Field | Type | Constraints / notes |
| --- | --- | --- |
| `uid` | string | Matches the Firebase Auth UID; up to 128 characters. |
| `email` | string | Up to 254 characters; must match the authenticated email on create. |
| `displayName` | string | Up to 100 characters. |
| `phone` | string | Up to 32 characters. |
| `shippingAddress` | map | Up to 12 keys; used by checkout (`line1`, `city`, `postalCode`, `country`). |
| `demoPaymentLabel` | string | Up to 80 characters; demo-only preference. |
| `role` | string | `customer` or `admin`. |
| `accountDisabled` | boolean | App-level suspension flag; new profiles start `false`. |
| `createdAt` | timestamp | Server timestamp. |

### `users/{uid}/cart/{bookId}`

| Field | Type | Constraints / notes |
| --- | --- | --- |
| `bookId` | string | Must equal the cart document ID. |
| `quantity` | integer | 1–99. |

### `users/{uid}/wishlist/{bookId}`

| Field | Type | Constraints / notes |
| --- | --- | --- |
| `bookId` | string | Must equal the wishlist document ID. |
| `createdAt` | timestamp | Must equal the server request time on create. |

### `orders/{orderId}`

| Field | Type | Constraints / notes |
| --- | --- | --- |
| `userId` | string | Must match the authenticated customer on create. |
| `items` | array | 1–50 embedded item maps. |
| `items[].bookId` | string | Book reference at purchase time. |
| `items[].title` | string | Snapshot of the book title. |
| `items[].author` | string | Snapshot of the book author. |
| `items[].price` | number | Snapshot of the unit price. |
| `items[].quantity` | integer | Purchased quantity. |
| `total` | number | 0–1,000,000; computed by the client for the demo flow. |
| `paymentMethod` | string | Must be `demo`. |
| `shippingAddress` | map | Up to 12 keys; copied from the customer profile. |
| `status` | string | `pending`, `processing`, `shipped`, `delivered`, or `cancelled`. New orders must be `pending`. |
| `createdAt` | timestamp | Server timestamp. |

### `reviews/{reviewId}`

| Field | Type | Constraints / notes |
| --- | --- | --- |
| `bookId` | string | Reviewed book; 1–128 characters. |
| `userId` | string | Review author; must match the authenticated user. |
| `rating` | integer | 1–5. |
| `comment` | string | Up to 2,000 characters in the rules; the UI limits input to 1,000. |
| `likes` | array | Up to 100 unique user IDs. |
| `createdAt` | timestamp | Server timestamp. |

## Access-control matrix

Security rules use an `activeUser(uid)` helper, which requires a signed-in owner whose `accountDisabled` flag is `false`. The `isAdmin()` helper requires `role == "admin"` and an active account.

| Collection | Read | Create | Update | Delete |
| --- | --- | --- | --- | --- |
| `books` | Public | Active admin only | Active admin only; `createdAt` unchanged | Active admin only |
| `users` | Self or admin | Self only; role must be `customer`; `accountDisabled` must be `false` | Self may change `displayName`, `phone`, `shippingAddress`, `demoPaymentLabel`; admin may only change `accountDisabled` | Never |
| `users/{uid}/cart` | Active owner | Active owner; valid `bookId` and quantity 1–99 | Active owner; valid cart item | Active owner |
| `users/{uid}/wishlist` | Active owner | Active owner; valid item and server timestamp | Never | Active owner |
| `orders` | Self or admin | Active owner; status must be `pending`; `userId` must be self | Admin only; only `status` may change | Never |
| `reviews` | Public | Active owner; `userId` must be self; empty `likes` | Author may edit rating/comment; any active user may add/remove only their own like | Never |
| Any unmatched path | Denied | Denied | Denied | Denied |

## Query and index notes

- `firestore.indexes.json` currently contains **no custom composite indexes**.
- Main query patterns:
  - `reviews` where `bookId == <id>`.
  - `orders` where `userId == <uid>`.
  - Full collection streams for `books`, `orders` (admin), and `users` (admin).
- Search, genre/author filtering, shelf filtering, and sorting happen in Dart after the catalog snapshot arrives; Firestore is not used for full-text search.
- `users/{uid}` and its subcollections are secured by ownership checks in the rules.

## Design notes

- **Denormalization is intentional:** order items copy title/author/price so order history does not change when a book is edited or deleted.
- **Profiles are created on first sign-in:** `ensureProfile` creates the `users/{uid}` document with `role = "customer"` and `accountDisabled = false`.
- **Admin bootstrap is manual:** an operator must set `users/{uid}.role` to `admin` in the Firebase Console once.
- **Suspension is app-level:** `accountDisabled` blocks the app through the profile stream and rules, but it does not disable the Firebase Authentication identity.
- **Checkout is a prototype:** the total is client-computed and no real payment provider is involved.
