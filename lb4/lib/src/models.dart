/// Моделі предметної області «Домашня бібліотека» та узагальнене сховище.
library;

/// Символ-роздільник полів у вхідному CSV-рядку.
const String csvFieldSeparator = ';';

/// Очікувана кількість полів у одному CSV-рядку про книгу.
const int expectedCsvFieldCount = 6;

/// Мінімально допустимий рік видання книги.
const int minPublicationYear = 1450;

/// Максимально допустимий рік видання книги.
const int maxPublicationYear = 2026;

/// Мінімально допустима кількість сторінок у книзі.
const int minPageCount = 1;

/// Максимально допустима кількість сторінок у книзі.
const int maxPageCount = 10000;

/// Контракт сутності, яка має унікальний рядковий ідентифікатор.
abstract interface class Identifiable {
  /// Унікальний ідентифікатор сутності.
  String get id;
}

/// Перелічення жанрів книг із українською назвою.
enum BookGenre {
  dystopia('Антиутопія'),
  scienceFiction('Фантастика'),
  drama('Драма'),
  classics('Класика'),
  prose('Проза'),
  thriller('Трилер'),
  programming('Програмування'),
  other('Інше');

  /// Локалізована назва жанру.
  final String titleUk;

  /// Створює елемент перелічення [BookGenre].
  const BookGenre(this.titleUk);

  /// Розпізнає жанр за системним ім'ям [name] або українською назвою [titleUk].
  static BookGenre fromNameOrLabel(String value) {
    final String normalized = value.trim().toLowerCase();
    for (final BookGenre genre in BookGenre.values) {
      if (genre.name.toLowerCase() == normalized ||
          genre.titleUk.toLowerCase() == normalized) {
        return genre;
      }
    }
    return BookGenre.other;
  }
}

/// Незмінна сутність книги предметної області «Домашня бібліотека».
class Book implements Identifiable {
  /// Автор книги.
  final String author;

  /// Назва книги.
  final String title;

  /// Рік видання.
  final int year;

  /// Кількість сторінок.
  final int pages;

  /// Жанр книги.
  final BookGenre genre;

  /// Дата прочитання.
  final DateTime readDate;

  /// Створює незмінний екземпляр книги [Book].
  const Book({
    required this.author,
    required this.title,
    required this.year,
    required this.pages,
    required this.genre,
    required this.readDate,
  });

  /// Розбирає один CSV-рядок [line] у незмінний екземпляр [Book].
  factory Book.fromCsv(String line) {
    final List<String> parts = line
        .split(csvFieldSeparator)
        .map((String item) => item.trim())
        .toList();

    if (parts.length != expectedCsvFieldCount) {
      throw FormatException(
        'Очікувалося $expectedCsvFieldCount полів, отримано ${parts.length}: "$line"',
      );
    }

    final int? parsedYear = int.tryParse(parts[2]);
    final int? parsedPages = int.tryParse(parts[3]);
    final DateTime? parsedDate = DateTime.tryParse(parts[5]);

    if (parts[0].isEmpty || parts[1].isEmpty) {
      throw FormatException('Порожній автор або назва у рядку "$line"');
    }
    if (parsedYear == null ||
        parsedYear < minPublicationYear ||
        parsedYear > maxPublicationYear) {
      throw FormatException('Некоректний рік видання "${parts[2]}"');
    }
    if (parsedPages == null ||
        parsedPages < minPageCount ||
        parsedPages > maxPageCount) {
      throw FormatException('Некоректна кількість сторінок "${parts[3]}"');
    }
    if (parsedDate == null) {
      throw FormatException('Некоректна дата прочитання "${parts[5]}"');
    }

    return Book(
      author: parts[0],
      title: parts[1],
      year: parsedYear,
      pages: parsedPages,
      genre: BookGenre.fromNameOrLabel(parts[4]),
      readDate: parsedDate,
    );
  }

  /// Відновлює екземпляр [Book] зі словника JSON із явними приведеннями типів.
  factory Book.fromJson(Map<String, Object?> json) {
    try {
      final String author = (json['author'] as String).trim();
      final String title = (json['title'] as String).trim();
      final int year = json['year'] as int;
      final int pages = json['pages'] as int;
      final String genreRaw = json['genre'] as String;
      final String readDateRaw = json['readDate'] as String;

      if (author.isEmpty || title.isEmpty) {
        throw const FormatException(
          'Поля author та title не можуть бути порожніми',
        );
      }
      if (year < minPublicationYear || year > maxPublicationYear) {
        throw FormatException(
          'Рік видання $year виходить за межі [$minPublicationYear..$maxPublicationYear]',
        );
      }
      if (pages < minPageCount || pages > maxPageCount) {
        throw FormatException(
          'Кількість сторінок $pages виходить за межі [$minPageCount..$maxPageCount]',
        );
      }

      final DateTime? readDate = DateTime.tryParse(readDateRaw);
      if (readDate == null) {
        throw FormatException(
          'Некоректний формат дати прочитання: "$readDateRaw"',
        );
      }

      return Book(
        author: author,
        title: title,
        year: year,
        pages: pages,
        genre: BookGenre.fromNameOrLabel(genreRaw),
        readDate: readDate,
      );
    } on TypeError catch (error) {
      throw FormatException('Помилка приведення типів у Book.fromJson: $error');
    }
  }

  /// Серіалізує книгу у JSON-сумісний словник.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'author': author,
      'title': title,
      'year': year,
      'pages': pages,
      'genre': genre.name,
      'readDate': readDate.toIso8601String().split('T').first,
    };
  }

  @override
  String get id => '${author.trim()}_${title.trim()}_$year';

  @override
  String toString() =>
      '$author — «$title» ($year р., $pages стор., ${genre.titleUk})';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is Book &&
        other.author == author &&
        other.title == title &&
        other.year == year &&
        other.pages == pages &&
        other.genre == genre &&
        other.readDate == readDate;
  }

  @override
  int get hashCode => Object.hash(author, title, year, pages, genre, readDate);
}

/// Узагальнене сховище сутностей предметної області в оперативній пам'яті.
class LibraryRepository<T extends Identifiable> {
  final Map<String, T> _items = <String, T>{};

  /// Додає або оновлює сутність [item] у сховищі.
  void add(T item) {
    _items[item.id] = item;
  }

  /// Додає всі елементи колекції [entries] до сховища.
  void addAll(Iterable<T> entries) {
    for (final T item in entries) {
      add(item);
    }
  }

  /// Шукає сутність за ідентифікатором [id] або повертає `null`.
  T? findById(String id) => _items[id];

  /// Видаляє сутність за ідентифікатором [id] та повертає видалений елемент.
  T? removeById(String id) => _items.remove(id);

  /// Повертає всі елементи сховища, що задовольняють предикат [test].
  Iterable<T> where(bool Function(T item) test) => _items.values.where(test);

  /// Незмінний перелік усіх елементів сховища.
  List<T> get all => List<T>.unmodifiable(_items.values);

  /// Кількість збережених елементів.
  int get length => _items.length;
}

/// Повертає стартовий набір книг для ініціалізації бібліотеки.
List<Book> defaultSeedBooks() {
  return <Book>[
    Book(
      author: 'Герберт Ф.',
      title: 'Дюна',
      year: 1965,
      pages: 704,
      genre: BookGenre.scienceFiction,
      readDate: DateTime(2026, 1, 18),
    ),
    Book(
      author: 'Ремарк Е. М.',
      title: 'Три товариші',
      year: 1936,
      pages: 480,
      genre: BookGenre.classics,
      readDate: DateTime(2026, 2, 21),
    ),
    Book(
      author: 'Мартін Р.',
      title: 'Чистий код',
      year: 2008,
      pages: 464,
      genre: BookGenre.programming,
      readDate: DateTime(2026, 3, 14),
    ),
    Book(
      author: 'Жадан С.',
      title: 'Інтернат',
      year: 2017,
      pages: 336,
      genre: BookGenre.prose,
      readDate: DateTime(2026, 6, 1),
    ),
    Book(
      author: 'Кінг С.',
      title: 'Зелена миля',
      year: 1996,
      pages: 432,
      genre: BookGenre.thriller,
      readDate: DateTime(2026, 6, 25),
    ),
  ];
}
