import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/book.dart';

class CartEntry {
  const CartEntry({required this.bookId, required this.quantity});

  final String bookId;
  final int quantity;
}

class StoreService {
  StoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _books =>
      _firestore.collection('books');

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _firestore.collection('users').doc(uid);

  Future<void> ensureProfile(User user) async {
    final profile = _user(user.uid);
    final existing = await profile.get();
    if (existing.exists) {
      final savedName = existing.data()?['displayName'] as String? ?? '';
      final authName = user.displayName?.trim() ?? '';
      if (savedName.isEmpty && authName.isNotEmpty) {
        await profile.update({'displayName': authName});
      }
      return;
    }

    await profile.set({
      'uid': user.uid,
      'email': user.email ?? '',
      'displayName': user.displayName ?? '',
      'phone': '',
      'shippingAddress': <String, String>{},
      'demoPaymentLabel': 'Demo checkout (no charge)',
      'role': 'customer',
      'accountDisabled': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<Map<String, dynamic>?> watchProfile(String uid) =>
      _user(uid).snapshots().map((snapshot) => snapshot.data());

  Stream<List<Book>> watchBooks() => _books.snapshots().map(
    (snapshot) => snapshot.docs.map(Book.fromFirestore).toList(growable: false),
  );

  Future<void> saveBook(Book book, {required bool isNew}) async {
    final reference = isNew ? _books.doc() : _books.doc(book.id);
    final data = book.toFirestore();
    if (!isNew) data.remove('createdAt');
    await reference.set(data, SetOptions(merge: !isNew));
  }

  Future<void> deleteBook(String bookId) => _books.doc(bookId).delete();

  CollectionReference<Map<String, dynamic>> _cart(String uid) =>
      _user(uid).collection('cart');

  Stream<List<CartEntry>> watchCart(String uid) => _cart(uid).snapshots().map(
    (snapshot) => snapshot.docs
        .map(
          (document) => CartEntry(
            bookId: document.id,
            quantity: (document.data()['quantity'] as num?)?.toInt() ?? 1,
          ),
        )
        .toList(growable: false),
  );

  Future<void> addToCart(String uid, String bookId) async {
    final reference = _cart(uid).doc(bookId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final quantity = (snapshot.data()?['quantity'] as num?)?.toInt() ?? 0;
      if (quantity >= 99) {
        throw StateError('A maximum of 99 copies can be added to the cart.');
      }
      transaction.set(reference, {'bookId': bookId, 'quantity': quantity + 1});
    });
  }

  Future<void> setCartQuantity(String uid, String bookId, int quantity) async {
    if (quantity < 1 || quantity > 99) {
      throw RangeError.range(quantity, 1, 99, 'quantity');
    }
    await _cart(uid).doc(bookId).update({'quantity': quantity});
  }

  Future<void> removeFromCart(String uid, String bookId) =>
      _cart(uid).doc(bookId).delete();

  CollectionReference<Map<String, dynamic>> _wishlist(String uid) =>
      _user(uid).collection('wishlist');

  Stream<List<String>> watchWishlist(String uid) => _wishlist(uid)
      .snapshots()
      .map((snapshot) => snapshot.docs.map((document) => document.id).toList());

  Future<void> toggleWishlist(String uid, String bookId) async {
    final reference = _wishlist(uid).doc(bookId);
    final snapshot = await reference.get();
    if (snapshot.exists) {
      await reference.delete();
    } else {
      await reference.set({
        'bookId': bookId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> updateProfile(
    String uid, {
    required String displayName,
    required String phone,
    required Map<String, String> shippingAddress,
    required String demoPaymentLabel,
  }) => _user(uid).update({
    'displayName': displayName,
    'phone': phone,
    'shippingAddress': shippingAddress,
    'demoPaymentLabel': demoPaymentLabel,
  });

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchReviews(
    String bookId,
  ) => _firestore
      .collection('reviews')
      .where('bookId', isEqualTo: bookId)
      .snapshots()
      .map((snapshot) => snapshot.docs);

  Future<void> addReview({
    required String uid,
    required String bookId,
    required int rating,
    required String comment,
  }) => _firestore.collection('reviews').add({
    'bookId': bookId,
    'userId': uid,
    'rating': rating,
    'comment': comment,
    'likes': <String>[],
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<void> toggleReviewLike(
    String reviewId,
    String uid,
    List<dynamic> likes,
  ) => _firestore.collection('reviews').doc(reviewId).update({
    'likes': likes.contains(uid)
        ? FieldValue.arrayRemove([uid])
        : FieldValue.arrayUnion([uid]),
  });

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchUserOrders(
    String uid,
  ) => _firestore
      .collection('orders')
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map((snapshot) => snapshot.docs);

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchAllOrders() =>
      _firestore
          .collection('orders')
          .snapshots()
          .map((snapshot) => snapshot.docs);

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchUsers() =>
      _firestore
          .collection('users')
          .snapshots()
          .map((snapshot) => snapshot.docs);

  Future<void> placeDemoOrder({
    required String uid,
    required List<CartEntry> cart,
    required List<Book> books,
    required Map<String, String> shippingAddress,
  }) async {
    if (cart.isEmpty) throw StateError('Your cart is empty.');
    final booksById = {for (final book in books) book.id: book};
    final items = <Map<String, dynamic>>[];
    var total = 0.0;
    for (final entry in cart) {
      final book = booksById[entry.bookId];
      if (book == null) {
        throw StateError('A book in your cart is no longer available.');
      }
      items.add({
        'bookId': book.id,
        'title': book.title,
        'author': book.author,
        'price': book.price,
        'quantity': entry.quantity,
      });
      total += book.price * entry.quantity;
    }

    final batch = _firestore.batch();
    final order = _firestore.collection('orders').doc();
    batch.set(order, {
      'userId': uid,
      'items': items,
      'total': total,
      'paymentMethod': 'demo',
      'shippingAddress': shippingAddress,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (final entry in cart) {
      batch.delete(_cart(uid).doc(entry.bookId));
    }
    await batch.commit();
  }

  Future<void> updateOrderStatus(String orderId, String status) =>
      _firestore.collection('orders').doc(orderId).update({'status': status});

  Future<void> setAccountDisabled(String uid, bool disabled) =>
      _user(uid).update({'accountDisabled': disabled});
}
