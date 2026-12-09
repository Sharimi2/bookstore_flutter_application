part of 'store_screen.dart';

mixin _AdminSection on State<StoreScreen> {
  StoreService get _store;
  void _showMessage(String message);

  Widget _adminTab(List<Book> books) => _AdminPanel(
    books: books,
    store: _store,
    onError: (error) => _showMessage('Admin action failed: $error'),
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
