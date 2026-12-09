part of 'store_screen.dart';

mixin _CartSection on State<StoreScreen> {
  StoreService get _store;
  set _tabIndex(int value);
  Future<void> _run(Future<void> Function() action);
  void _showMessage(String message);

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
}
