part of 'store_screen.dart';

mixin _DiscoverSection on State<StoreScreen> {
  StoreService get _store;
  String get _search;
  set _search(String value);
  String get _genre;
  set _genre(String value);
  String get _author;
  set _author(String value);
  String get _shelf;
  set _shelf(String value);
  _SortMode get _sort;
  set _sort(_SortMode value);
  Future<void> _run(Future<void> Function() action);
  void _openBook(Book book);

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
