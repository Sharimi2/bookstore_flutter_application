import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/book.dart';
import '../services/store_service.dart';

part 'discover_screen.dart';
part 'wishlist_screen.dart';
part 'cart_screen.dart';
part 'orders_screen.dart';
part 'profile_screen.dart';
part 'admin_screen.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({required this.user, super.key});

  final User user;

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen>
    with
        _DiscoverSection,
        _WishlistSection,
        _CartSection,
        _OrdersSection,
        _ProfileSection,
        _AdminSection {
  @override
  final _store = StoreService();
  @override
  final _searchController = TextEditingController();
  late final Future<void> _profileReady;
  @override
  int _tabIndex = 0;
  @override
  String _search = '';
  @override
  String _genre = 'All';
  @override
  String _author = 'All';
  @override
  String _shelf = 'All books';
  @override
  _SortMode _sort = _SortMode.popular;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _profileReady = _store.ensureProfile(widget.user);
  }

  @override
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Something went wrong: $error')));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _profileReady,
    builder: (context, readySnapshot) {
      if (readySnapshot.hasError) {
        return _messagePage(
          'Could not load your profile: ${readySnapshot.error}',
        );
      }
      if (readySnapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return StreamBuilder<Map<String, dynamic>?>(
        stream: _store.watchProfile(widget.user.uid),
        builder: (context, profileSnapshot) {
          if (profileSnapshot.hasError) {
            return _messagePage(
              'Could not load your profile: ${profileSnapshot.error}',
            );
          }
          if (!profileSnapshot.hasData) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          final profile = profileSnapshot.data ?? const <String, dynamic>{};
          if (profile['accountDisabled'] == true) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_outline, size: 44),
                      const SizedBox(height: 12),
                      const Text(
                        'This account is currently disabled.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: FirebaseAuth.instance.signOut,
                        icon: const Icon(Icons.logout),
                        label: const Text('Sign out'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          final isAdmin = profile['role'] == 'admin';
          final destinations = _destinations(isAdmin);
          if (!isAdmin && _tabIndex == destinations.length) _tabIndex = 0;
          return StreamBuilder<List<Book>>(
            stream: _store.watchBooks(),
            builder: (context, booksSnapshot) {
              if (booksSnapshot.hasError) {
                return _messagePage(
                  'Could not load the catalog: ${booksSnapshot.error}',
                );
              }
              if (!booksSnapshot.hasData) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              final books = booksSnapshot.data!;
              return Scaffold(
                appBar: AppBar(
                  title: const Text(
                    'Paper & Pine',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Shopping cart',
                      onPressed: () => setState(() => _tabIndex = 2),
                      icon: const Icon(Icons.shopping_bag_outlined),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                body: IndexedStack(
                  index: _tabIndex,
                  children: [
                    _homeTab(books),
                    _wishlistTab(books),
                    _cartTab(books, profile),
                    _ordersTab(),
                    _profileTab(profile),
                    if (isAdmin) _adminTab(books),
                  ],
                ),
                bottomNavigationBar: NavigationBar(
                  selectedIndex: _tabIndex,
                  onDestinationSelected: (index) =>
                      setState(() => _tabIndex = index),
                  destinations: destinations,
                ),
              );
            },
          );
        },
      );
    },
  );

  List<NavigationDestination> _destinations(bool isAdmin) => [
    const NavigationDestination(
      icon: Icon(Icons.storefront_outlined),
      selectedIcon: Icon(Icons.storefront),
      label: 'Discover',
    ),
    const NavigationDestination(
      icon: Icon(Icons.favorite_border),
      selectedIcon: Icon(Icons.favorite),
      label: 'Wishlist',
    ),
    const NavigationDestination(
      icon: Icon(Icons.shopping_bag_outlined),
      selectedIcon: Icon(Icons.shopping_bag),
      label: 'Cart',
    ),
    const NavigationDestination(
      icon: Icon(Icons.local_shipping_outlined),
      selectedIcon: Icon(Icons.local_shipping),
      label: 'Orders',
    ),
    const NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Profile',
    ),
    if (isAdmin)
      const NavigationDestination(
        icon: Icon(Icons.admin_panel_settings_outlined),
        selectedIcon: Icon(Icons.admin_panel_settings),
        label: 'Admin',
      ),
  ];

  @override
  void _openBook(Book book) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => BookDetailsScreen(
        book: book,
        user: widget.user,
        store: _store,
        onError: (error) => _showMessage('Action failed: $error'),
      ),
    ),
  );

  @override
  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _messagePage(String message) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    ),
  );
}

class _BookCover extends StatelessWidget {
  const _BookCover({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    if (book.coverUrl.trim().isEmpty) {
      return _placeholder();
    }
    return Image.network(
      book.coverUrl,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _placeholder(),
    );
  }

  Widget _placeholder() => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFDCE8DF), Color(0xFFF0E5D2)],
      ),
    ),
    child: const Center(
      child: Icon(Icons.menu_book_rounded, size: 44, color: Color(0xFF315847)),
    ),
  );
}

class _BookListTile extends StatelessWidget {
  const _BookListTile({
    required this.book,
    required this.onTap,
    required this.trailing,
  });

  final Book book;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      onTap: onTap,
      leading: SizedBox(width: 48, height: 62, child: _BookCover(book: book)),
      title: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${book.author}  ·  ${_money(book.price)}'),
      trailing: trailing,
    ),
  );
}

class BookDetailsScreen extends StatefulWidget {
  const BookDetailsScreen({
    required this.book,
    required this.user,
    required this.store,
    required this.onError,
    super.key,
  });

  final Book book;
  final User user;
  final StoreService store;
  final ValueChanged<Object> onError;

  @override
  State<BookDetailsScreen> createState() => _BookDetailsScreenState();
}

class _BookDetailsScreenState extends State<BookDetailsScreen> {
  int _rating = 5;
  final _reviewController = TextEditingController();

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      widget.onError(error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.book.title)),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        SizedBox(
          height: 260,
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.72,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: _BookCover(book: widget.book),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          widget.book.title,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          'by ${widget.book.author}  ·  ${widget.book.genre}',
          style: const TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 10),
        Text(
          _money(widget.book.price),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: const Color(0xFF315847),
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          widget.book.description.isEmpty
              ? 'A new story is waiting to be discovered.'
              : widget.book.description,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _run(
                  () => widget.store.addToCart(widget.user.uid, widget.book.id),
                ),
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('Add to cart'),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: () => _run(
                () => widget.store.toggleWishlist(
                  widget.user.uid,
                  widget.book.id,
                ),
              ),
              child: const Icon(Icons.favorite_border),
            ),
          ],
        ),
        const Divider(height: 34),
        Text('Reader reviews', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        _reviewForm(),
        const SizedBox(height: 12),
        StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
          stream: widget.store.watchReviews(widget.book.id),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('Could not load reviews: ${snapshot.error}');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final reviews = [...snapshot.data!]
              ..sort((a, b) => _orderTime(b).compareTo(_orderTime(a)));
            if (reviews.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text('No reviews yet. Be the first to share a thought.'),
              );
            }
            final ratingTotal = reviews.fold<int>(
              0,
              (total, review) =>
                  total + ((review.data()['rating'] as num?)?.toInt() ?? 0),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Average ${(ratingTotal / reviews.length).toStringAsFixed(1)} '
                  'from ${reviews.length} review${reviews.length == 1 ? '' : 's'}',
                ),
                const SizedBox(height: 8),
                for (final review in reviews) _reviewTile(review),
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget _reviewForm() => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Leave a review',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          Row(
            children: [
              for (var star = 1; star <= 5; star++)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _rating = star),
                  icon: Icon(
                    star <= _rating ? Icons.star : Icons.star_border,
                    color: const Color(0xFFE7A63A),
                  ),
                ),
            ],
          ),
          TextField(
            controller: _reviewController,
            maxLength: 1000,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'What did you think of this book?',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () async {
                final text = _reviewController.text.trim();
                if (text.isEmpty) return;
                try {
                  await widget.store.addReview(
                    uid: widget.user.uid,
                    bookId: widget.book.id,
                    rating: _rating,
                    comment: text,
                  );
                  if (mounted) _reviewController.clear();
                } catch (error) {
                  widget.onError(error);
                }
              },
              child: const Text('Post review'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _reviewTile(QueryDocumentSnapshot<Map<String, dynamic>> review) {
    final data = review.data();
    final likes = data['likes'] as List<dynamic>? ?? const [];
    final isLiked = likes.contains(widget.user.uid);
    final rating = (data['rating'] as num?)?.toInt() ?? 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  List.filled(rating, '★').join(),
                  style: const TextStyle(color: Color(0xFFE7A63A)),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _run(
                    () => widget.store.toggleReviewLike(
                      review.id,
                      widget.user.uid,
                      likes,
                    ),
                  ),
                  icon: Icon(
                    isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                    size: 17,
                  ),
                  label: Text('${likes.length}'),
                ),
              ],
            ),
            Text(data['comment'] as String? ?? ''),
          ],
        ),
      ),
    );
  }
}

Widget _emptyState(
  String title,
  String message, {
  IconData icon = Icons.auto_stories_outlined,
}) => Center(
  child: SingleChildScrollView(
    padding: const EdgeInsets.all(28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 44, color: const Color(0xFF315847)),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        const SizedBox(height: 5),
        Text(message, textAlign: TextAlign.center),
      ],
    ),
  ),
);

String _money(double amount) => '\$${amount.toStringAsFixed(2)}';

DateTime _orderTime(QueryDocumentSnapshot<Map<String, dynamic>> order) {
  final createdAt = order.data()['createdAt'];
  return createdAt is Timestamp
      ? createdAt.toDate()
      : DateTime.fromMillisecondsSinceEpoch(0);
}

String _statusLabel(String status) => switch (status) {
  'pending' => 'Order placed',
  'processing' => 'Preparing',
  'shipped' => 'On the way',
  'delivered' => 'Delivered',
  'cancelled' => 'Cancelled',
  _ => status,
};

String _statusDescription(String status) => switch (status) {
  'pending' => 'Your order has been received.',
  'processing' => 'Your books are being prepared.',
  'shipped' => 'Your package is on the way.',
  'delivered' => 'Your order has been delivered.',
  'cancelled' => 'This order was cancelled.',
  _ => 'Status updated: $status',
};

String _dateOnly(DateTime date) =>
    '${date.year}-${_two(date.month)}-${_two(date.day)}';

String _two(int value) => value.toString().padLeft(2, '0');
