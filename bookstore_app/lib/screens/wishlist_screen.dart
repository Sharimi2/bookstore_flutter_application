part of 'store_screen.dart';

mixin _WishlistSection on State<StoreScreen> {
  StoreService get _store;
  Future<void> _run(Future<void> Function() action);
  void _openBook(Book book);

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
}
