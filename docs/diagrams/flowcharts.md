# Flowcharts

[Back to diagram index](./README.md)

These flowcharts describe the main user journeys and decision points implemented by the app.

## 1. Authentication and access control

```mermaid
flowchart TD
    Start([Launch app]) --> Init[Initialize Flutter bindings and Firebase]
    Init --> Gate[AuthGate listens to authStateChanges]
    Gate --> HasSession{Existing Firebase session?}

    HasSession -- No --> AuthScreen[Show AuthScreen]
    AuthScreen --> Action{Sign in or create account?}

    Action -- "Create account" --> Register[createUserWithEmailAndPassword]
    Register --> Name[Optionally update display name]
    Name --> Ensure[StoreService.ensureProfile]
    Ensure --> Session[Session established]

    Action -- "Sign in" --> Login[signInWithEmailAndPassword]
    Login --> Session

    AuthScreen --> Forgot[Forgot password?]
    Forgot --> ResetMail[sendPasswordResetEmail]
    ResetMail --> AuthScreen

    HasSession -- Yes --> Store[Open StoreScreen]
    Session --> Store
    Store --> Watch["ensureProfile + watch users/{uid}"]
    Watch --> Disabled{accountDisabled == true?}

    Disabled -- Yes --> Blocked[Show disabled-account screen]
    Blocked --> SignOut[Sign out]
    Disabled -- No --> Role{role == admin?}

    Role -- Yes --> AdminTabs[Customer tabs + Admin tab]
    Role -- No --> CustomerTabs[Customer tabs only]

    classDef startEnd fill:#E8F0EA,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef decision fill:#F0E5D2,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef action fill:#FFFFFF,stroke:#315847,stroke-width:1.5px,color:#222923
    class Start,SignOut startEnd
    class HasSession,Action,Disabled,Role decision
    class Init,Gate,AuthScreen,Register,Name,Ensure,Session,Login,Forgot,ResetMail,Store,Watch,Blocked,AdminTabs,CustomerTabs action
```

## 2. Shopping and demo checkout

```mermaid
flowchart TD
    Browse([Open Discover tab]) --> Catalog[Read books snapshot]
    Catalog --> Filter[Search / filter / sort client-side]
    Filter --> Select[Select a book]
    Select --> Details[Book details screen]

    Details --> Choice{Action}
    Choice -- "Wishlist" --> Wishlist[Toggle wishlist entry]
    Choice -- "Review" --> Review[Open review form]
    Choice -- "Add to cart" --> AddCart[addToCart transaction]
    AddCart --> QtyLimit{Quantity already 99?}

    QtyLimit -- Yes --> CartError[Show maximum-quantity error]
    QtyLimit -- No --> Cart[Cart tab]

    Cart --> CartAction{Manage cart}
    CartAction -- "Increase / decrease" --> SetQty[setCartQuantity 1-99]
    CartAction -- "Remove" --> RemoveItem[Delete cart document]
    SetQty --> Cart
    RemoveItem --> Cart

    Cart --> Checkout{Shipping line1 and city set?}
    Checkout -- No --> Profile[Open Profile tab]
    Profile --> SaveAddress[Save shipping address]
    SaveAddress --> Cart
    Checkout -- Yes --> Confirm{Confirm demo order?}

    Confirm -- No --> Cart
    Confirm -- Yes --> Place[placeDemoOrder]

    Place --> Order["Create orders/{id} with status pending"]
    Place --> Clear[Delete purchased cart items]
    Order --> History[Orders tab shows order and status]
    Clear --> History

    classDef startEnd fill:#E8F0EA,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef decision fill:#F0E5D2,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef action fill:#FFFFFF,stroke:#315847,stroke-width:1.5px,color:#222923
    class Browse startEnd
    class Choice,QtyLimit,CartAction,Checkout,Confirm decision
    class Catalog,Filter,Select,Details,Wishlist,Review,AddCart,CartError,Cart,SetQty,RemoveItem,Profile,SaveAddress,Place,Order,Clear,History action
```

## 3. Reviews and likes

```mermaid
flowchart TD
    Open([Open book details]) --> Reviews[Stream reviews for bookId]
    Reviews --> Action{What does the user do?}

    Action -- "Write review" --> Form[Choose 1-5 stars and enter comment]
    Form --> Valid{Comment is not empty?}
    Valid -- No --> Form
    Valid -- Yes --> Add[addReview]
    Add --> Refresh[Reviews stream refreshes]
    Refresh --> Average[Recompute average rating and count]

    Action -- "Like / unlike review" --> Like[toggleReviewLike]
    Like --> Array[arrayUnion or arrayRemove current uid]
    Array --> Refresh

    classDef startEnd fill:#E8F0EA,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef decision fill:#F0E5D2,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef action fill:#FFFFFF,stroke:#315847,stroke-width:1.5px,color:#222923
    class Open startEnd
    class Action,Valid decision
    class Reviews,Form,Add,Refresh,Average,Like,Array action
```

## 4. Admin workspace

```mermaid
flowchart TD
    Admin([Admin signs in]) --> Role{role == admin?}
    Role -- No --> Customer[Customer tabs only]
    Role -- Yes --> Panel[Open Admin tab]

    Panel --> Section{Choose section}
    Section -- "Books" --> Books[Book management]
    Section -- "Orders" --> Orders[Order management]
    Section -- "Accounts" --> Accounts[Account directory]

    Books --> BookAction{Add, edit, or delete?}
    BookAction -- "Add / edit" --> Editor[Complete book form]
    Editor --> Validate{Form valid?}
    Validate -- No --> Editor
    Validate -- Yes --> Save[saveBook]
    Save --> BookList[Catalog updates]
    BookAction -- "Delete" --> ConfirmDelete{Confirm deletion?}
    ConfirmDelete -- No --> Books
    ConfirmDelete -- Yes --> Delete[deleteBook]
    Delete --> BookList

    Orders --> AllOrders[watchAllOrders]
    AllOrders --> Status[Select new status]
    Status --> UpdateOrder[updateOrderStatus]
    UpdateOrder --> CustomerView[Customer sees updated status]

    Accounts --> Users[watchUsers]
    Users --> Toggle{Disable or re-enable?}
    Toggle --> Self{Target is current admin?}
    Self -- Yes --> Accounts
    Self -- No --> ConfirmToggle{Confirm change?}
    ConfirmToggle -- No --> Accounts
    ConfirmToggle -- Yes --> SetFlag[setAccountDisabled]
    SetFlag --> Accounts

    classDef startEnd fill:#E8F0EA,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef decision fill:#F0E5D2,stroke:#315847,stroke-width:1.5px,color:#222923
    classDef action fill:#FFFFFF,stroke:#315847,stroke-width:1.5px,color:#222923
    class Admin startEnd
    class Role,Section,BookAction,Validate,ConfirmDelete,Toggle,Self,ConfirmToggle decision
    class Customer,Panel,Books,Orders,Accounts,Editor,Save,BookList,Delete,AllOrders,Status,UpdateOrder,CustomerView,Users,SetFlag action
```

## Notes

- All Firestore writes are checked again by `firestore.rules`; the flowcharts show the intended UI path, not the security boundary.
- The demo checkout deliberately avoids card collection and payment-provider calls.
- An admin cannot disable their own account from the account directory.
