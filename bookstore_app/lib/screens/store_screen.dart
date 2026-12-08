import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/book.dart';
import '../services/store_service.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({required this.user, super.key});

  final User user;

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  final _store = StoreService();
  late final Future<void> _profileReady;
  int _tabIndex = 0;
  String _search = '';
  String _genre = 'All';
  String _author = 'All';
  String _shelf = 'All books';
  _SortMode _sort = _SortMode.popular;

  @override
  void initState() {
    super.initState();
    _profileReady = _store.ensureProfile(widget.user);
  }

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

  Widget _homeTab(List<Book> books) => StreamBuilder<List<String>>(
    stream: _store.watchWishlist(widget.user.uid),
    builder: (context, wishlistSnapshot) {
      final wishlistIds = wishlistSnapshot.data?.toSet() ?? <String>{};
      final genres = books.map((book) => book.genre).toSet().toList()..sort();
      final authors = books.map((book) => book.author).toSet().toList()..sort();
      var filteredBooks = books.where((book) {
        final matchesShelf = switch (_shelf) {
          'Bestsellers' => book.isBestseller,
          'New arrivals' => book.isNewArrival,
          _ => true,
        };
        return matchesShelf &&
            (_genre == 'All' || book.genre == _genre) &&
            (_author == 'All' || book.author == _author) &&
            book.matches(_search);
      }).toList();
      switch (_sort) {
        case _SortMode.popular:
          filteredBooks.sort((a, b) => b.popularity.compareTo(a.popularity));
        case _SortMode.priceLow:
          filteredBooks.sort((a, b) => a.price.compareTo(b.price));
        case _SortMode.priceHigh:
          filteredBooks.sort((a, b) => b.price.compareTo(a.price));
        case _SortMode.releaseDate:
          filteredBooks.sort((a, b) => b.releaseDate.compareTo(a.releaseDate));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Find your next favorite',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text('Thoughtful reads, ready to come home with you.'),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (value) => setState(() => _search = value),
                  decoration: const InputDecoration(
                    hintText: 'Search title, author or genre',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final shelf in [
                        'All books',
                        'Bestsellers',
                        'New arrivals',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(shelf),
                            selected: _shelf == shelf,
                            onSelected: (_) => setState(() => _shelf = shelf),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final genre in ['All', ...genres])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: Text(genre),
                                  selected: _genre == genre,
                                  onSelected: (_) =>
                                      setState(() => _genre = genre),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    PopupMenuButton<_SortMode>(
                      tooltip: 'Sort books',
                      initialValue: _sort,
                      onSelected: (value) => setState(() => _sort = value),
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: _SortMode.popular,
                          child: Text('Most popular'),
                        ),
                        PopupMenuItem(
                          value: _SortMode.priceLow,
                          child: Text('Price: low to high'),
                        ),
                        PopupMenuItem(
                          value: _SortMode.priceHigh,
                          child: Text('Price: high to low'),
                        ),
                        PopupMenuItem(
                          value: _SortMode.releaseDate,
                          child: Text('Newest release'),
                        ),
                      ],
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(Icons.tune),
                      ),
                    ),
                  ],
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final author in ['All', ...authors])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(
                              author == 'All' ? 'All authors' : author,
                            ),
                            selected: _author == author,
                            onSelected: (_) => setState(() => _author = author),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filteredBooks.isEmpty
                ? _emptyState(
                    books.isEmpty
                        ? 'The shelves are waiting for their first books.'
                        : 'No books match those filters.',
                    books.isEmpty
                        ? 'An administrator can add books from the Admin tab.'
                        : 'Try a different search or category.',
                    icon: Icons.menu_book_outlined,
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth > 950
                          ? 4
                          : constraints.maxWidth > 600
                          ? 3
                          : 2;
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.57,
                        ),
                        itemCount: filteredBooks.length,
                        itemBuilder: (context, index) => _BookCard(
                          book: filteredBooks[index],
                          isWishlisted: wishlistIds.contains(
                            filteredBooks[index].id,
                          ),
                          onWishlist: () => _run(
                            () => _store.toggleWishlist(
                              widget.user.uid,
                              filteredBooks[index].id,
                            ),
                          ),
                          onAddToCart: () => _run(
                            () => _store.addToCart(
                              widget.user.uid,
                              filteredBooks[index].id,
                            ),
                          ),
                          onTap: () => _openBook(filteredBooks[index]),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );

  Widget _wishlistTab(List<Book> books) => StreamBuilder<List<String>>(
    stream: _store.watchWishlist(widget.user.uid),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _emptyState('Wishlist unavailable', '${snapshot.error}');
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final ids = snapshot.data!.toSet();
      final wishlistBooks = books
          .where((book) => ids.contains(book.id))
          .toList();
      if (wishlistBooks.isEmpty) {
        return _emptyState(
          'Your wishlist is ready.',
          'Save books you would love to read later.',
          icon: Icons.favorite_border,
        );
      }
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Your wishlist',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          for (final book in wishlistBooks)
            _BookListTile(
              book: book,
              onTap: () => _openBook(book),
              trailing: IconButton(
                tooltip: 'Remove from wishlist',
                onPressed: () =>
                    _run(() => _store.toggleWishlist(widget.user.uid, book.id)),
                icon: const Icon(Icons.favorite, color: Color(0xFFB05D56)),
              ),
            ),
        ],
      );
    },
  );

  Widget _cartTab(
    List<Book> books,
    Map<String, dynamic> profile,
  ) => StreamBuilder<List<CartEntry>>(
    stream: _store.watchCart(widget.user.uid),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _emptyState('Cart unavailable', '${snapshot.error}');
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final entries = snapshot.data!;
      final booksById = {for (final book in books) book.id: book};
      final availableEntries = entries
          .where((entry) => booksById.containsKey(entry.bookId))
          .toList();
      final total = availableEntries.fold<double>(
        0,
        (runningTotal, entry) =>
            runningTotal + booksById[entry.bookId]!.price * entry.quantity,
      );
      if (entries.isEmpty) {
        return _emptyState(
          'Your cart is taking a little break.',
          'Add a book from Discover when you are ready.',
          icon: Icons.shopping_bag_outlined,
        );
      }
      return Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  'Your cart',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                for (final entry in entries)
                  if (booksById[entry.bookId] case final book?)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 64,
                              height: 82,
                              child: _BookCover(book: book),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    book.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(book.author),
                                  const SizedBox(height: 5),
                                  Text(_money(book.price * entry.quantity)),
                                  Row(
                                    children: [
                                      IconButton(
                                        tooltip: 'Decrease quantity',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: entry.quantity == 1
                                            ? () => _run(
                                                () => _store.removeFromCart(
                                                  widget.user.uid,
                                                  entry.bookId,
                                                ),
                                              )
                                            : () => _run(
                                                () => _store.setCartQuantity(
                                                  widget.user.uid,
                                                  entry.bookId,
                                                  entry.quantity - 1,
                                                ),
                                              ),
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                        ),
                                      ),
                                      Text('${entry.quantity}'),
                                      IconButton(
                                        tooltip: 'Increase quantity',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _run(
                                          () => _store.setCartQuantity(
                                            widget.user.uid,
                                            entry.bookId,
                                            entry.quantity + 1,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove from cart',
                              onPressed: () => _run(
                                () => _store.removeFromCart(
                                  widget.user.uid,
                                  entry.bookId,
                                ),
                              ),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ListTile(
                      title: const Text('A book is no longer available'),
                      trailing: IconButton(
                        tooltip: 'Remove unavailable book',
                        onPressed: () => _run(
                          () => _store.removeFromCart(
                            widget.user.uid,
                            entry.bookId,
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE9E6DE))),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        _money(total),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: availableEntries.isEmpty
                          ? null
                          : () => _checkout(availableEntries, books, profile),
                      icon: const Icon(Icons.lock_open),
                      label: const Text('Place demo order'),
                    ),
                  ),
                  const Text(
                    'Prototype checkout only — no payment is collected.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _checkout(
    List<CartEntry> entries,
    List<Book> books,
    Map<String, dynamic> profile,
  ) async {
    final address =
        (profile['shippingAddress'] as Map?)?.map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ) ??
        <String, String>{};
    if ((address['line1'] ?? '').trim().isEmpty ||
        (address['city'] ?? '').trim().isEmpty) {
      setState(() => _tabIndex = 4);
      _showMessage('Add a shipping address in your profile before checkout.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Place demo order?'),
        content: const Text(
          'This prototype will save an order record for testing. '
          'It will not charge you or process a real payment.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm order'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await _store.placeDemoOrder(
          uid: widget.user.uid,
          cart: entries,
          books: books,
          shippingAddress: address,
        );
        if (mounted) _showMessage('Demo order placed.');
      } catch (error) {
        if (mounted) _showMessage('Could not place demo order: $error');
      }
    }
  }

  Widget _ordersTab() =>
      StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        stream: _store.watchUserOrders(widget.user.uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _emptyState('Orders unavailable', '${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final orders = [...snapshot.data!]
            ..sort((a, b) => _orderTime(b).compareTo(_orderTime(a)));
          if (orders.isEmpty) {
            return _emptyState(
              'No orders yet.',
              'Your order history and delivery updates will appear here.',
              icon: Icons.local_shipping_outlined,
            );
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                'Order history',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              for (final order in orders) _OrderCard(order: order),
            ],
          );
        },
      );

  Widget _profileTab(Map<String, dynamic> profile) => _ProfilePanel(
    profile: profile,
    onSave: (name, phone, address, payment) => _run(
      () => _store.updateProfile(
        widget.user.uid,
        displayName: name,
        phone: phone,
        shippingAddress: address,
        demoPaymentLabel: payment,
      ),
    ),
    onSignOut: () => _run(FirebaseAuth.instance.signOut),
  );

  Widget _adminTab(List<Book> books) => _AdminPanel(
    books: books,
    store: _store,
    onError: (error) => _showMessage('Admin action failed: $error'),
  );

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

enum _SortMode { popular, priceLow, priceHigh, releaseDate }

class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.book,
    required this.isWishlisted,
    required this.onWishlist,
    required this.onAddToCart,
    required this.onTap,
  });

  final Book book;
  final bool isWishlisted;
  final VoidCallback onWishlist;
  final VoidCallback onAddToCart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    margin: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _BookCover(book: book),
                Positioned(
                  top: 5,
                  right: 5,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.92),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: isWishlisted
                          ? 'Remove from wishlist'
                          : 'Add to wishlist',
                      visualDensity: VisualDensity.compact,
                      onPressed: onWishlist,
                      icon: Icon(
                        isWishlisted ? Icons.favorite : Icons.favorite_border,
                        color: isWishlisted
                            ? const Color(0xFFB05D56)
                            : const Color(0xFF315847),
                      ),
                    ),
                  ),
                ),
                if (book.isBestseller || book.isNewArrival)
                  Positioned(
                    top: 10,
                    left: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF315847),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        child: Text(
                          book.isBestseller ? 'BESTSELLER' : 'NEW',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 0),
            child: Text(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              book.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 6, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _money(book.price),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                IconButton(
                  tooltip: 'Add to cart',
                  visualDensity: VisualDensity.compact,
                  onPressed: onAddToCart,
                  icon: const Icon(Icons.add_shopping_cart),
                ),
              ],
            ),
          ),
        ],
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

class _ProfilePanel extends StatefulWidget {
  const _ProfilePanel({
    required this.profile,
    required this.onSave,
    required this.onSignOut,
  });

  final Map<String, dynamic> profile;
  final Future<void> Function(
    String name,
    String phone,
    Map<String, String> address,
    String payment,
  )
  onSave;
  final Future<void> Function() onSignOut;

  @override
  State<_ProfilePanel> createState() => _ProfilePanelState();
}

class _ProfilePanelState extends State<_ProfilePanel> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _line1;
  late final TextEditingController _city;
  late final TextEditingController _postalCode;
  late final TextEditingController _country;
  String _payment = 'Demo checkout (no charge)';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final address = widget.profile['shippingAddress'] as Map? ?? const {};
    _name = TextEditingController(
      text: widget.profile['displayName'] as String? ?? '',
    );
    _phone = TextEditingController(
      text: widget.profile['phone'] as String? ?? '',
    );
    _line1 = TextEditingController(text: address['line1'] as String? ?? '');
    _city = TextEditingController(text: address['city'] as String? ?? '');
    _postalCode = TextEditingController(
      text: address['postalCode'] as String? ?? '',
    );
    _country = TextEditingController(text: address['country'] as String? ?? '');
    final savedPayment = widget.profile['demoPaymentLabel'] as String?;
    if (savedPayment != null && _paymentOptions.contains(savedPayment)) {
      _payment = savedPayment;
    }
  }

  static const _paymentOptions = [
    'Demo checkout (no charge)',
    'Demo voucher (no charge)',
  ];

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _line1.dispose();
    _city.dispose();
    _postalCode.dispose();
    _country.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text('Your profile', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 5),
      Text(widget.profile['email'] as String? ?? ''),
      const SizedBox(height: 18),
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Name'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(labelText: 'Phone (optional)'),
      ),
      const SizedBox(height: 18),
      Text('Shipping address', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 10),
      TextField(
        controller: _line1,
        decoration: const InputDecoration(labelText: 'Street address'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _city,
        decoration: const InputDecoration(labelText: 'City'),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _postalCode,
              decoration: const InputDecoration(labelText: 'Postal code'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _country,
              decoration: const InputDecoration(labelText: 'Country'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      DropdownButtonFormField<String>(
        initialValue: _payment,
        decoration: const InputDecoration(labelText: 'Demo payment option'),
        items: _paymentOptions
            .map(
              (option) => DropdownMenuItem(value: option, child: Text(option)),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _payment = value);
        },
      ),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'These are demo labels only. The app does not collect card details or process payments.',
          style: TextStyle(color: Colors.black54, fontSize: 12),
        ),
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: _saving
            ? null
            : () async {
                setState(() => _saving = true);
                try {
                  await widget.onSave(_name.text.trim(), _phone.text.trim(), {
                    'line1': _line1.text.trim(),
                    'city': _city.text.trim(),
                    'postalCode': _postalCode.text.trim(),
                    'country': _country.text.trim(),
                  }, _payment);
                } finally {
                  if (mounted) setState(() => _saving = false);
                }
              },
        child: _saving
            ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Save profile'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () async => widget.onSignOut(),
        icon: const Icon(Icons.logout),
        label: const Text('Sign out'),
      ),
    ],
  );
}

class _AdminPanel extends StatefulWidget {
  const _AdminPanel({
    required this.books,
    required this.store,
    required this.onError,
  });

  final List<Book> books;
  final StoreService store;
  final ValueChanged<Object> onError;

  @override
  State<_AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<_AdminPanel> {
  int _section = 0;

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      widget.onError(error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Admin workspace',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Books')),
                ButtonSegment(value: 1, label: Text('Orders')),
                ButtonSegment(value: 2, label: Text('Accounts')),
              ],
              selected: {_section},
              onSelectionChanged: (selection) =>
                  setState(() => _section = selection.first),
            ),
          ],
        ),
      ),
      Expanded(
        child: switch (_section) {
          0 => _bookManagement(),
          1 => _orderManagement(),
          _ => _accountDirectory(),
        },
      ),
    ],
  );

  Widget _bookManagement() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => _editBook(),
            icon: const Icon(Icons.add),
            label: const Text('Add a book'),
          ),
        ),
      ),
      Expanded(
        child: widget.books.isEmpty
            ? _emptyState('No books yet', 'Add the first listing above.')
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  for (final book in widget.books)
                    _BookListTile(
                      book: book,
                      onTap: () => _editBook(book),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') {
                            _editBook(book);
                          } else {
                            _confirmDelete(book);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    ],
  );

  Future<void> _editBook([Book? existing]) async {
    final book = await showDialog<Book>(
      context: context,
      builder: (context) => _BookEditor(existing: existing),
    );
    if (book != null) {
      await _run(() => widget.store.saveBook(book, isNew: existing == null));
    }
  }

  Future<void> _confirmDelete(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this book?'),
        content: Text('“${book.title}” will be removed from the catalog.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() => widget.store.deleteBook(book.id));
    }
  }

  Widget _orderManagement() =>
      StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        stream: widget.store.watchAllOrders(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final orders = [...snapshot.data!]
            ..sort((a, b) => _orderTime(b).compareTo(_orderTime(a)));
          if (orders.isEmpty) {
            return _emptyState(
              'No orders yet',
              'Customer orders will appear here.',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              for (final order in orders)
                _OrderCard(
                  order: order,
                  admin: true,
                  onStatus: (status) => _run(
                    () => widget.store.updateOrderStatus(order.id, status),
                  ),
                ),
            ],
          );
        },
      );

  Widget _accountDirectory() =>
      StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        stream: widget.store.watchUsers(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.isEmpty) {
            return _emptyState(
              'No accounts found',
              'New customer profiles appear here.',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Account directory',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 8),
              for (final user in snapshot.data!)
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: Text(
                      user.data()['displayName'] as String? ??
                          user.data()['email'] as String? ??
                          'Customer',
                    ),
                    subtitle: Text(
                      '${user.data()['email'] ?? ''}  ·  '
                      '${user.data()['accountDisabled'] == true ? 'disabled' : 'active'}',
                    ),
                    trailing: IconButton(
                      tooltip: user.data()['accountDisabled'] == true
                          ? 'Re-enable account access'
                          : 'Disable account access',
                      onPressed:
                          user.id == FirebaseAuth.instance.currentUser?.uid
                          ? null
                          : () => _confirmAccountToggle(user),
                      icon: Icon(
                        user.data()['accountDisabled'] == true
                            ? Icons.lock_open
                            : Icons.block,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );

  Future<void> _confirmAccountToggle(
    QueryDocumentSnapshot<Map<String, dynamic>> user,
  ) async {
    final disabled = user.data()['accountDisabled'] == true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          disabled ? 'Re-enable account?' : 'Disable account access?',
        ),
        content: Text(
          disabled
              ? 'This customer will be able to use the app again.'
              : 'This blocks the customer from using this app. It does not disable their Firebase Authentication identity.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(disabled ? 'Re-enable' : 'Disable'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() => widget.store.setAccountDisabled(user.id, !disabled));
    }
  }
}

class _BookEditor extends StatefulWidget {
  const _BookEditor({this.existing});

  final Book? existing;

  @override
  State<_BookEditor> createState() => _BookEditorState();
}

class _BookEditorState extends State<_BookEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _author;
  late final TextEditingController _genre;
  late final TextEditingController _description;
  late final TextEditingController _cover;
  late final TextEditingController _price;
  late final TextEditingController _popularity;
  late final TextEditingController _releaseDate;
  late bool _bestseller;
  late bool _newArrival;

  @override
  void initState() {
    super.initState();
    final book = widget.existing;
    _title = TextEditingController(text: book?.title ?? '');
    _author = TextEditingController(text: book?.author ?? '');
    _genre = TextEditingController(text: book?.genre ?? '');
    _description = TextEditingController(text: book?.description ?? '');
    _cover = TextEditingController(text: book?.coverUrl ?? '');
    _price = TextEditingController(text: book?.price.toStringAsFixed(2) ?? '');
    _popularity = TextEditingController(
      text: book?.popularity.toString() ?? '0',
    );
    _releaseDate = TextEditingController(
      text: _dateOnly(book?.releaseDate ?? DateTime.now()),
    );
    _bestseller = book?.isBestseller ?? false;
    _newArrival = book?.isNewArrival ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _genre.dispose();
    _description.dispose();
    _cover.dispose();
    _price.dispose();
    _popularity.dispose();
    _releaseDate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'Add book' : 'Edit book'),
    content: SizedBox(
      width: 480,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_title, 'Title', required: true),
              _field(_author, 'Author', required: true),
              _field(_genre, 'Genre', required: true),
              _field(_description, 'Description', maxLines: 3),
              _field(
                _cover,
                'Cover image URL (optional)',
                keyboardType: TextInputType.url,
              ),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      _price,
                      'Price',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      numeric: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      _popularity,
                      'Popularity score',
                      keyboardType: TextInputType.number,
                      integer: true,
                    ),
                  ),
                ],
              ),
              _field(
                _releaseDate,
                'Release date (YYYY-MM-DD)',
                keyboardType: TextInputType.datetime,
                date: true,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _bestseller,
                onChanged: (value) =>
                    setState(() => _bestseller = value ?? false),
                title: const Text('Bestseller'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _newArrival,
                onChanged: (value) =>
                    setState(() => _newArrival = value ?? false),
                title: const Text('New arrival'),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          final date = DateTime.tryParse(_releaseDate.text.trim());
          final price = double.tryParse(_price.text.trim());
          final popularity = int.tryParse(_popularity.text.trim());
          if (date == null || price == null || popularity == null) return;
          Navigator.pop(
            context,
            Book(
              id: widget.existing?.id ?? '',
              title: _title.text.trim(),
              author: _author.text.trim(),
              genre: _genre.text.trim(),
              description: _description.text.trim(),
              coverUrl: _cover.text.trim(),
              price: price,
              popularity: popularity,
              releaseDate: date,
              isBestseller: _bestseller,
              isNewArrival: _newArrival,
            ),
          );
        },
        child: const Text('Save book'),
      ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    bool numeric = false,
    bool integer = false,
    bool date = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.isEmpty) return '$label is required.';
        if (numeric &&
            (double.tryParse(text) == null || double.parse(text) < 0)) {
          return 'Enter a valid non-negative number.';
        }
        if (integer && (int.tryParse(text) == null || int.parse(text) < 0)) {
          return 'Enter a valid non-negative whole number.';
        }
        if (date && DateTime.tryParse(text) == null) {
          return 'Enter a valid date in YYYY-MM-DD format.';
        }
        return null;
      },
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, this.admin = false, this.onStatus});

  final QueryDocumentSnapshot<Map<String, dynamic>> order;
  final bool admin;
  final ValueChanged<String>? onStatus;

  @override
  Widget build(BuildContext context) {
    final data = order.data();
    final items = data['items'] as List<dynamic>? ?? const [];
    final status = data['status'] as String? ?? 'pending';
    final date = _orderTime(order);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Order ${order.id.substring(0, order.id.length < 8 ? order.id.length : 8)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (admin)
                  PopupMenuButton<String>(
                    tooltip: 'Update delivery status',
                    initialValue: status,
                    onSelected: onStatus,
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'pending', child: Text('Pending')),
                      PopupMenuItem(
                        value: 'processing',
                        child: Text('Processing'),
                      ),
                      PopupMenuItem(value: 'shipped', child: Text('Shipped')),
                      PopupMenuItem(
                        value: 'delivered',
                        child: Text('Delivered'),
                      ),
                      PopupMenuItem(
                        value: 'cancelled',
                        child: Text('Cancelled'),
                      ),
                    ],
                    child: Chip(label: Text(_statusLabel(status))),
                  )
                else
                  Chip(label: Text(_statusLabel(status))),
              ],
            ),
            Text('${date.year}-${_two(date.month)}-${_two(date.day)}'),
            const SizedBox(height: 8),
            for (final item in items)
              if (item is Map)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${item['title'] ?? 'Book'}  ×${item['quantity'] ?? 1}',
                  ),
                ),
            const SizedBox(height: 4),
            Text(
              'Total ${_money((data['total'] as num?)?.toDouble() ?? 0)}  ·  Demo checkout',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 7),
            Text(
              'Delivery: ${_statusDescription(status)}',
              style: const TextStyle(color: Colors.black54),
            ),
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
  child: Padding(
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
