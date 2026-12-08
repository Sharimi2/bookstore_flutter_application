import 'package:cloud_firestore/cloud_firestore.dart';

class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.genre,
    required this.description,
    required this.coverUrl,
    required this.price,
    required this.popularity,
    required this.releaseDate,
    required this.isBestseller,
    required this.isNewArrival,
  });

  final String id;
  final String title;
  final String author;
  final String genre;
  final String description;
  final String coverUrl;
  final double price;
  final int popularity;
  final DateTime releaseDate;
  final bool isBestseller;
  final bool isNewArrival;

  factory Book.fromFirestore(DocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data() ?? const <String, dynamic>{};
    final releaseDate = data['releaseDate'];
    return Book(
      id: document.id,
      title: data['title'] as String? ?? '',
      author: data['author'] as String? ?? '',
      genre: data['genre'] as String? ?? '',
      description: data['description'] as String? ?? '',
      coverUrl: data['coverUrl'] as String? ?? '',
      price: (data['price'] as num?)?.toDouble() ?? 0,
      popularity: (data['popularity'] as num?)?.toInt() ?? 0,
      releaseDate: releaseDate is Timestamp
          ? releaseDate.toDate()
          : DateTime.tryParse(releaseDate as String? ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0),
      isBestseller: data['isBestseller'] as bool? ?? false,
      isNewArrival: data['isNewArrival'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'author': author,
    'genre': genre,
    'description': description,
    'coverUrl': coverUrl,
    'price': price,
    'popularity': popularity,
    'releaseDate': Timestamp.fromDate(releaseDate),
    'isBestseller': isBestseller,
    'isNewArrival': isNewArrival,
    'createdAt': FieldValue.serverTimestamp(),
  };

  bool matches(String query) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return true;
    return title.toLowerCase().contains(normalizedQuery) ||
        author.toLowerCase().contains(normalizedQuery) ||
        genre.toLowerCase().contains(normalizedQuery);
  }
}
