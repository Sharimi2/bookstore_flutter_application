import 'package:flutter_test/flutter_test.dart';

import 'package:bookstore_app/models/book.dart';

void main() {
  test('book search matches title, author, and genre case-insensitively', () {
    final book = Book(
      id: 'one',
      title: 'The Green Library',
      author: 'A. Reader',
      genre: 'Fantasy',
      description: '',
      coverUrl: '',
      price: 12.5,
      popularity: 0,
      releaseDate: DateTime(2025),
      isBestseller: false,
      isNewArrival: false,
    );

    expect(book.matches('green'), isTrue);
    expect(book.matches('A. READER'), isTrue);
    expect(book.matches('fantasy'), isTrue);
    expect(book.matches('history'), isFalse);
    expect(book.matches('  '), isTrue);
  });
}
