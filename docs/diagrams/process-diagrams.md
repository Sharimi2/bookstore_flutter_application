# Process Diagrams

[Back to diagram index](./README.md)

These sequence diagrams show the runtime interactions between the Flutter UI, Firebase Authentication, and Cloud Firestore.

## 1. Registration and profile bootstrap

```mermaid
sequenceDiagram
    autonumber
    actor Customer
    participant UI as AuthScreen / AuthGate
    participant Auth as Firebase Authentication
    participant DB as Cloud Firestore

    Customer->>UI: Enter name, email, and password
    UI->>Auth: createUserWithEmailAndPassword(email, password)
    Auth-->>UI: UserCredential

    opt Name was provided
        UI->>Auth: user.updateDisplayName(name)
        UI->>Auth: user.reload()
    end

    UI->>DB: ensureProfile(user) — after registration or on StoreScreen init
    DB-->>UI: users/{uid} snapshot

    alt Profile already exists
        UI->>DB: Update empty displayName if needed
    else New profile
        UI->>DB: set users/{uid}
        Note right of DB: uid, email, displayName, phone,<br/>shippingAddress, demoPaymentLabel,<br/>role=customer, accountDisabled=false, createdAt
    end

    DB-->>UI: Profile stream
    UI-->>Customer: Signed in and shown StoreScreen
```

## 2. Sign-in and access control gate

```mermaid
sequenceDiagram
    autonumber
    actor Customer
    participant UI as AuthScreen / AuthGate
    participant Auth as Firebase Authentication
    participant DB as Cloud Firestore

    Customer->>UI: Enter email and password
    UI->>Auth: signInWithEmailAndPassword(email, password)
    Auth-->>UI: User

    UI->>DB: watchProfile(uid)
    DB-->>UI: users/{uid} snapshot

    alt accountDisabled is true
        UI-->>Customer: Show disabled-account screen
        Customer->>UI: Sign out
        UI->>Auth: signOut()
    else Account is active
        UI-->>Customer: Show customer tabs
        opt role == "admin"
            UI-->>Customer: Also show Admin tab
        end
    end
```

## 3. Password reset

```mermaid
sequenceDiagram
    autonumber
    actor Customer
    participant UI as AuthScreen
    participant Auth as Firebase Authentication

    Customer->>UI: Enter email and tap "Forgot password?"
    UI->>UI: Validate email contains "@"
    alt Email is invalid or empty
        UI-->>Customer: Ask for an email address
    else Email is valid
        UI->>Auth: sendPasswordResetEmail(email)
        Auth-->>UI: Success or user-not-found
        UI-->>Customer: Show reset-email confirmation
    end
```

## 4. Add to cart transaction

```mermaid
sequenceDiagram
    autonumber
    actor Customer
    participant UI as Book card / Book details
    participant DB as Cloud Firestore

    Customer->>UI: Tap "Add to cart"
    UI->>DB: runTransaction()
    DB-->>UI: users/{uid}/cart/{bookId} snapshot

    alt Existing quantity >= 99
        UI-->>Customer: Show maximum-copies error
    else Quantity below limit
        UI->>DB: set quantity = current + 1
        DB-->>UI: Commit transaction
        DB-->>UI: Cart snapshot refreshes
        UI-->>Customer: Updated cart badge and contents
    end
```

## 5. Demo checkout

```mermaid
sequenceDiagram
    autonumber
    actor Customer
    participant Cart as Cart tab
    participant Store as StoreService
    participant DB as Cloud Firestore

    Customer->>Cart: Tap "Place demo order"
    Cart->>Cart: Read shippingAddress from profile

    alt line1 or city is missing
        Cart-->>Customer: Open Profile tab and ask for an address
    else Address is present
        Cart-->>Customer: Show confirmation dialog
        Customer->>Cart: Confirm order

        Cart->>Store: placeDemoOrder(uid, cart, books, address)
        Store->>Store: Validate every cart book still exists
        Store->>Store: Build item snapshots and compute total

        Store->>DB: batch.set(orders/{orderId})
        Note right of DB: userId, items, total,<br/>paymentMethod="demo", shippingAddress,<br/>status="pending", createdAt
        Store->>DB: batch.delete(each cart item)
        Store->>DB: batch.commit()

        DB-->>Store: Batch committed
        Store-->>Cart: Order created
        Cart-->>Customer: "Demo order placed."
        DB-->>Customer: Orders tab shows pending order
    end
```

## 6. Review and review-like

```mermaid
sequenceDiagram
    autonumber
    actor Customer
    participant UI as BookDetailsScreen
    participant DB as Cloud Firestore

    Customer->>UI: Choose 1-5 stars and enter a comment
    Customer->>UI: Tap "Post review"
    UI->>DB: add reviews/{reviewId}
    Note right of DB: bookId, userId, rating,<br/>comment, likes=[], createdAt
    DB-->>UI: Reviews stream refreshes
    UI-->>Customer: Average rating and review list update

    Customer->>UI: Tap like on a review
    UI->>DB: update likes
    alt User has not liked it
        Note right of DB: arrayUnion([uid])
    else User already liked it
        Note right of DB: arrayRemove([uid])
    end
    DB-->>UI: Updated review snapshot
    UI-->>Customer: Like count updates
```

## 7. Admin actions

```mermaid
sequenceDiagram
    autonumber
    actor Admin
    participant UI as AdminPanel
    participant DB as Cloud Firestore

    Admin->>UI: Open Admin tab
    UI->>DB: Watch books, orders, and users
    DB-->>UI: Live snapshots

    alt Add or edit a book
        Admin->>UI: Complete book editor
        UI->>DB: saveBook(book, isNew)
        DB-->>UI: Catalog snapshot refreshes
    else Delete a book
        Admin->>UI: Confirm deletion
        UI->>DB: deleteBook(bookId)
        DB-->>UI: Catalog snapshot refreshes
    else Update an order
        Admin->>UI: Choose new status
        UI->>DB: updateOrderStatus(orderId, status)
        DB-->>UI: Orders snapshot refreshes
    else Suspend or reactivate an account
        Admin->>UI: Confirm account change
        UI->>DB: setAccountDisabled(uid, disabled)
        DB-->>UI: User directory and customer access update
    end
```

## Notes

- `StoreService` is the single data-access layer used by the screens.
- All reads are live Firestore snapshot streams, so the UI refreshes automatically after writes.
- Security rules reject operations that do not match the caller's role or ownership, even if the UI allows the action.
