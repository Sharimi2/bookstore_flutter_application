# Data Flow Diagrams (DFDs)

[Back to diagram index](./README.md)

These diagrams show how data moves between the users, the Flutter application, Firebase Authentication, and Cloud Firestore.

## Level 0 — Context diagram

The bookstore is treated as a single system. Customers and administrators interact with it, while Firebase Authentication and Cloud Firestore are external services.

```mermaid
flowchart LR
    Customer(["Customer"])
    Admin(["Administrator"])
    System["0<br/>Paper & Pine Bookstore"]
    Auth[("Firebase Authentication")]
    Firestore[("Cloud Firestore")]

    Customer -->|"credentials, profile, search/filter, cart, wishlist, reviews, orders"| System
    System -->|"catalog, profile, cart totals, order status, reviews"| Customer

    Admin -->|"book CRUD, order status updates, account suspension"| System
    System -->|"catalog, all orders, user directory"| Admin

    System -->|"sign-up / sign-in / reset requests"| Auth
    Auth -->|"user session and ID token"| System

    System -->|"reads, writes, transactions, batches"| Firestore
    Firestore -->|"snapshots and query results"| System

    classDef actor fill:#E8F0EA,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef process fill:#F0E5D2,stroke:#315847,stroke-width:2px,color:#222923
    classDef store fill:#FFFFFF,stroke:#315847,stroke-width:1.5px,color:#222923
    class Customer,Admin actor
    class System process
    class Auth,Firestore store
```

## Level 1 — Main processes and data stores

The system is expanded into the processes implemented by the Flutter screens and `StoreService`, with the Firestore collections they read and write.

```mermaid
flowchart LR
    Customer(["Customer"])
    Admin(["Administrator"])
    Auth[("Firebase Authentication")]

    subgraph APP["Paper & Pine Flutter Application"]
        P1["1.0<br/>Authentication & Profile"]
        P2["2.0<br/>Catalog Discovery"]
        P3["3.0<br/>Wishlist"]
        P4["4.0<br/>Cart & Demo Checkout"]
        P5["5.0<br/>Order Tracking"]
        P6["6.0<br/>Reviews & Likes"]
        P7["7.0<br/>Admin Management"]
    end

    subgraph DATA["Cloud Firestore"]
        D1[("D1 users")]
        D2[("D2 books")]
        D3[("D3 users/{uid}/cart")]
        D4[("D4 users/{uid}/wishlist")]
        D5[("D5 orders")]
        D6[("D6 reviews")]
    end

    Customer -->|"credentials"| P1
    P1 -->|"auth requests"| Auth
    Auth -->|"session"| P1
    P1 <-->|"profile reads/writes"| D1

    Customer -->|"search, filters, sorting"| P2
    D2 -->|"book snapshots"| P2
    D4 -->|"wishlist IDs"| P2
    P2 -->|"catalog results"| Customer

    Customer -->|"save / remove book"| P3
    D4 <-->|"wishlist entries"| P3
    D2 -->|"book lookup"| P3

    Customer -->|"add / update / remove item"| P4
    D3 <-->|"cart entries"| P4
    D1 -->|"shipping address"| P4
    D2 -->|"price and availability"| P4
    P4 -->|"new pending order"| D5
    P4 -->|"clear purchased items"| D3

    Customer -->|"view order history"| P5
    D5 -->|"order snapshots"| P5
    P5 -->|"delivery status"| Customer

    Customer -->|"rating, comment, like"| P6
    D6 <-->|"review documents"| P6
    D2 -->|"book reference"| P6

    Admin -->|"book CRUD, order status, account access"| P7
    D2 <-->|"catalog reads/writes"| P7
    D5 <-->|"all orders / status updates"| P7
    D1 <-->|"account directory"| P7

    classDef actor fill:#E8F0EA,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef process fill:#F0E5D2,stroke:#315847,stroke-width:2px,color:#222923
    classDef store fill:#FFFFFF,stroke:#315847,stroke-width:1.5px,color:#222923
    class Customer,Admin actor
    class P1,P2,P3,P4,P5,P6,P7 process
    class D1,D2,D3,D4,D5,D6,Auth store
```

## Process dictionary

| Process | Implemented by | Responsibility |
| --- | --- | --- |
| **1.0 Authentication & Profile** | `AuthGate`, `AuthScreen`, `StoreService.ensureProfile` | Registration, sign-in, password reset, sign-out, profile bootstrap, and account-disabled checks. |
| **2.0 Catalog Discovery** | `Discover` tab, `Book.matches`, `watchBooks` | Read the catalog and apply client-side search, genre/author filters, shelves, and sorting. |
| **3.0 Wishlist** | `Wishlist` tab, `toggleWishlist`, `watchWishlist` | Add/remove saved books and list them for the signed-in user. |
| **4.0 Cart & Demo Checkout** | `Cart` tab, `addToCart`, `setCartQuantity`, `placeDemoOrder` | Manage cart quantities and create a pending demo order in a batch write. |
| **5.0 Order Tracking** | `Orders` tab, `watchUserOrders` | Show the signed-in user's order history and delivery status. |
| **6.0 Reviews & Likes** | `BookDetailsScreen`, `addReview`, `toggleReviewLike` | Create reviews, show average ratings, and like/unlike reviews. |
| **7.0 Admin Management** | `AdminPanel`, `saveBook`, `deleteBook`, `updateOrderStatus`, `setAccountDisabled` | Manage books, all orders, and customer account access. |

## Data store dictionary

| Store | Firestore path | Main contents |
| --- | --- | --- |
| **D1 users** | `users/{uid}` | Profile, shipping address, demo payment label, role, account-disabled flag. |
| **D2 books** | `books/{bookId}` | Catalog listing, pricing, popularity, release date, shelf flags. |
| **D3 cart** | `users/{uid}/cart/{bookId}` | Book reference and quantity for the signed-in user. |
| **D4 wishlist** | `users/{uid}/wishlist/{bookId}` | Book reference and creation timestamp. |
| **D5 orders** | `orders/{orderId}` | Order items, total, shipping address, demo payment method, status. |
| **D6 reviews** | `reviews/{reviewId}` | Book/user references, rating, comment, likes, timestamp. |

## Key data-flow notes

- The catalog is read as a live `books` snapshot stream; search, filtering, and sorting are performed **client-side**.
- Cart quantities are updated inside a **Firestore transaction** and capped at 99.
- Checkout writes an order and deletes the user's cart documents in a single **batch**.
- Order item details are **denormalized snapshots** (`bookId`, `title`, `author`, `price`, `quantity`) so historical orders remain readable if a catalog entry changes.
- Firestore Security Rules enforce owner/admin access on every read and write; the app UI is not the security boundary.
