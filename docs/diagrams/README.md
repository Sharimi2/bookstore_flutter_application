# Paper & Pine Bookstore — Architecture Diagrams

This folder documents the architecture of the **Paper & Pine** Flutter/Firebase bookstore application. The diagrams are written in **Mermaid** and render directly on GitHub and in most Markdown viewers.

The content is derived from:

- [`bookstore_app/lib/`](../../bookstore_app/lib/)
- [`bookstore_app/firestore.rules`](../../bookstore_app/firestore.rules)
- [`bookstore_app/firestore.indexes.json`](../../bookstore_app/firestore.indexes.json)

## Diagram index

| Document | Contents |
| --- | --- |
| [Data Flow Diagrams (DFDs)](./dfd.md) | Level 0 context diagram and Level 1 process/data-store diagram. |
| [Flowcharts](./flowcharts.md) | Authentication, shopping/checkout, review, and admin workflows. |
| [Process Diagrams](./process-diagrams.md) | Sequence diagrams for registration, sign-in, cart, checkout, reviews, and admin actions. |
| [Database Design](./database-design.md) | Firestore document model, ER diagram, field dictionary, relationships, and access rules. |

## System at a glance

- **Client:** Flutter app (`bookstore_app/`) using Material 3.
- **Authentication:** Firebase Authentication with email/password.
- **Database:** Cloud Firestore with real-time snapshot streams.
- **Roles:** `customer` and `admin`, stored on `users/{uid}.role`.
- **Checkout:** demo-only order creation; no real payment processing.

## Diagram conventions

| DFD concept | Mermaid representation |
| --- | --- |
| External entity | Stadium/rounded node |
| Process | Rectangle node |
| Data store | Cylinder node |
| Data flow | Labelled arrow |

Firestore is a NoSQL document database, so the database design uses a conceptual ER diagram plus collection/field tables rather than SQL DDL.
