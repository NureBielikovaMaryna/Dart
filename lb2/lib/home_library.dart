/// Об'єктно-орієнтована модель предметної області «Домашня бібліотека» (ЛР 2).
library;

/// Символ-роздільник полів у вхідному CSV-рядку.
const String fieldSeparator = ';';

/// Очікувана кількість полів у одному CSV-рядку про книгу.
const int expectedFieldCount = 6;

/// Мінімально допустимий рік видання книги.
const int minPublicationYear = 1450;

/// Максимально допустимий рік видання книги.
const int maxPublicationYear = 2026;

/// Мінімально допустима кількість сторінок у книзі.
const int minPageCount = 1;

/// Максимально допустима кількість сторінок у книзі.
const int maxPageCount = 10000;

/// Поріг сторінок, починаючи з якого книга вважається об'ємною.
const int largeBookPagesThreshold = 300;

/// Орієнтовна швидкість читання (сторінок за годину).
const double averagePagesPerHour = 35.0;

/// Мінімальна довжина прізвища для часткового маскування.
const int minMaskableSurnameLength = 2;

/// Символ маскування літер прізвища.
const String maskSymbol = '*';

/// Роздільник стовпців у консольному звіті.
const String defaultColumnSeparator = ' | ';

/// Символ лінії розділення у звіті.
const String reportDividerChar = '-';

/// Ширина лінії розділення у звіті.
const int reportDividerWidth = 74;

/// Назва автора для книги-заглушки за замовчуванням.
const String defaultPlaceholderAuthor = 'Невідомий А.';

/// Назва книги-заглушки за замовчуванням.
const String defaultPlaceholderTitle = 'Без назви';

/// Рейтинг за замовчуванням для завершеної книги.
const double defaultBookRating = 5.0;

/// Мінімальний рейтинг для визначення шедевра у зіставленні зі зразком.
const double masterpieceMinRating = 4.5;

/// Мінімальний рейтинг для рекомендованої книги у зіставленні зі зразком.
const double recommendedMinRating = 4.0;

/// Частка прочитаного для визначення екватора книги.
const double halfProgressRatio = 0.5;

/// Перший пріоритет у черзі читання.
const int topReadingPriority = 1;

/// Базовий бал пріоритету для запланованої книги.
const int plannedBaseScore = 40;

/// Множник пріоритету для запланованої книги.
const int plannedPriorityMultiplier = 10;

/// Базовий бал для книги, що читається зараз.
const int inProgressBaseScore = 70;

/// Множник прогресу для книги, що читається зараз.
const int inProgressPercentMultiplier = 30;

/// Базовий бал для вже прочитаної книги.
const int completedBaseScore = 10;

/// Регулярний вираз з іменованими групами для перевірки формату «Прізвище І. Б.».
final RegExp authorPattern = RegExp(
  r'^(?<surname>[А-ЯІЇЄҐA-Z][а-яіїєґa-zʼ’\-]+)\s+(?<initials>(?:[А-ЯІЇЄҐA-Z]\.\s*)+)$',
);

/// Набір вхідних CSV-рядків (містить коректні записи та навмисно пошкоджені).
const List<String> rawLibraryRecords = <String>[
  'Орвелл Дж.;1984;1949;328;Антиутопія;2025-11-12',
  'Бредбері Р.;451 градус за Фаренгейтом;1953;256;Фантастика;2025-12-03',
  'Герберт Ф.;Дюна;1965;704;Фантастика;2026-01-18',
  'Кіз Д.;Квіти для Елджернона;1966;312;Драма;2026-02-05',
  'Ремарк Е. М.;Три товариші;1936;480;Класика;2026-02-21',
  'Мартін Р.;Чистий код;2008;464;Програмування;2026-03-14',
  'Стругацькі А. Б.;Пікнік на узбіччі;1972;224;Фантастика;2026-04-02',
  'Гакслі О.;Прекрасний новий світ;1932;288;Антиутопія;2026-04-19',
  'Забужко О.;Польові дослідження з українського сексу;1996;176;Проза;2026-05-10',
  'Жадан С.;Інтернат;2017;336;Проза;2026-06-01',
  'Кінг С.;Зелена миля;1996;432;Трилер;2026-06-25',
  'Гемінґвей Е.;Старий і море;1952;128;Класика;2026-07-14',
  'Гант Е.;Прагматичний програміст;1999;352;Програмування;2026-08-09',
  'Франко І. Я.;Захар Беркут;1883;240;Класика;2026-09-15',
  // Навмисно пошкоджений запис 1: відсутнє поле дати прочитання.
  'Помилковий Автор;Книга без дати;2020;200;Драма',
  // Навмисно пошкоджений запис 2: нечислове значення кількості сторінок.
  'Сапковський А.;Відьмак;1993;багато;Фентезі;2026-09-01',
  // Навмисно пошкоджений запис 3: некоректна дата прочитання.
  'Азімов А.;Фундація;1951;255;Фантастика;не-дата',
];

/// Методи розширення для рядків предметної області бібліотеки.
extension BookStringExtension on String {
  /// Перевіряє, чи відповідає рядок формату «Прізвище І. Б.».
  bool get isValidAuthorFormat => authorPattern.hasMatch(trim());

  /// Маскує середню частину прізвища автора за допомогою `replaceAllMapped`.
  String maskSurname() {
    return replaceAllMapped(authorPattern, (Match match) {
      if (match is! RegExpMatch) {
        return match.group(0) ?? this;
      }
      final String? surname = match.namedGroup('surname');
      final String? initials = match.namedGroup('initials');
      if (surname == null || initials == null) {
        return match.group(0) ?? this;
      }
      if (surname.length <= minMaskableSurnameLength) {
        return '${surname[0]}$maskSymbol $initials';
      }
      final String hiddenMiddle = maskSymbol * (surname.length - 2);
      return '${surname[0]}$hiddenMiddle${surname[surname.length - 1]} $initials';
    });
  }
}

/// Методи розширення для роботи з датами прочитання книг.
extension BookDateTimeExtension on DateTime {
  /// Повертає кількість повних днів від поточної дати до [referenceDate].
  int daysElapsedUntil([DateTime? referenceDate]) {
    final DateTime current = referenceDate ?? DateTime.now();
    return current.difference(this).inDays;
  }

  /// Форматує дату у рядок стандарту ISO-8601 (`YYYY-MM-DD`).
  String toIsoDateOnly() => toIso8601String().split('T').first;
}

/// Перелічення жанрів книг із українською назвою та ознакою художньої літератури.
enum BookGenre {
  dystopia('Антиутопія', isFiction: true),
  scienceFiction('Фантастика', isFiction: true),
  drama('Драма', isFiction: true),
  classics('Класика', isFiction: true),
  prose('Проза', isFiction: true),
  thriller('Трилер', isFiction: true),
  fantasy('Фентезі', isFiction: true),
  programming('Програмування', isFiction: false),
  other('Інше', isFiction: false);

  /// Локалізована назва жанру.
  final String titleUk;

  /// Ознака належності жанру до художньої літератури.
  final bool isFiction;

  /// Константний конструктор елемента перелічення [BookGenre].
  const BookGenre(this.titleUk, {required this.isFiction});

  /// Розпізнає жанр за текстовою назвою [label].
  static BookGenre fromLabel(String label) {
    final String normalized = label.trim().toLowerCase();
    for (final BookGenre genre in BookGenre.values) {
      if (genre.titleUk.toLowerCase() == normalized) {
        return genre;
      }
    }
    return BookGenre.other;
  }

  /// Формує текстову мітку жанру із зазначенням категорії літератури.
  String formatBadge() {
    final String kind = isFiction ? 'художня' : 'нон-фікшн';
    return '$titleUk ($kind)';
  }
}

/// Контракт сутності, яка має унікальний рядковий ідентифікатор.
abstract interface class Identifiable {
  /// Унікальний ідентифікатор об'єкта.
  String get id;
}

/// Абстрактний базовий клас для будь-якого елемента домашньої бібліотеки.
abstract class LibraryEntry {
  /// Автор твору.
  String get author;

  /// Назва твору.
  String get title;

  /// Рік видання або випуску.
  int get year;

  /// Створює екземпляр базового елемента бібліотеки.
  const LibraryEntry();
}

/// Домішка форматування бібліографічного посилання для підкласів [LibraryEntry].
mixin CitationFormatter on LibraryEntry {
  /// Формує короткий бібліографічний опис елемента бібліотеки.
  String formatCitation({bool maskAuthor = false}) {
    final String displayAuthor = maskAuthor ? author.maskSurname() : author;
    return '$displayAuthor «$title» ($year р.)';
  }
}

/// Незмінна сутність книги, оголошена за допомогою первинного конструктора Dart 3.13.
class Book(
  @override final String author,
  @override final String title,
  @override final int year,
  final int pages,
  final BookGenre genre,
  final DateTime readDate,
) extends LibraryEntry with CitationFormatter implements Identifiable {
  /// Внутрішній кеш створених екземплярів книг.
  static final Map<String, Book> _cache = <String, Book>{};

  /// Розбирає один CSV-рядок [line] та створює екземпляр [Book].
  ///
  /// Генерує [FormatException], якщо формат рядка або діапазони значень некоректні.
  factory Book.fromCsv(String line) {
    final List<String> parts = line
        .split(fieldSeparator)
        .map((String item) => item.trim())
        .toList();

    if (parts.length != expectedFieldCount) {
      throw FormatException(
        'Очікувалося $expectedFieldCount полів, отримано ${parts.length}: "$line"',
      );
    }

    final String parsedAuthor = parts[0];
    final String parsedTitle = parts[1];
    final int? parsedYear = int.tryParse(parts[2]);
    final int? parsedPages = int.tryParse(parts[3]);
    final BookGenre parsedGenre = BookGenre.fromLabel(parts[4]);
    final DateTime? parsedDate = DateTime.tryParse(parts[5]);

    if (parsedAuthor.isEmpty || parsedTitle.isEmpty) {
      throw FormatException('Порожній автор або назва у рядку "$line"');
    }
    if (parsedYear == null ||
        parsedYear < minPublicationYear ||
        parsedYear > maxPublicationYear) {
      throw FormatException(
        'Некоректний рік видання "${parts[2]}" у записі "$parsedTitle"',
      );
    }
    if (parsedPages == null ||
        parsedPages < minPageCount ||
        parsedPages > maxPageCount) {
      throw FormatException(
        'Некоректна кількість сторінок "${parts[3]}" у записі "$parsedTitle"',
      );
    }
    if (parsedDate == null) {
      throw FormatException(
        'Некоректна дата прочитання "${parts[5]}" у записі "$parsedTitle"',
      );
    }

    return Book(
      parsedAuthor,
      parsedTitle,
      parsedYear,
      parsedPages,
      parsedGenre,
      parsedDate,
    );
  }

  /// Повертає кешований екземпляр [Book] або створює й зберігає новий у кеші.
  factory Book.cached({
    required String author,
    required String title,
    required int year,
    required int pages,
    required BookGenre genre,
    required DateTime readDate,
  }) {
    final String key = '$author|$title|$year';
    return _cache.putIfAbsent(
      key,
      () => Book(author, title, year, pages, genre, readDate),
    );
  }

  /// Повертає резервний екземпляр книги зі значеннями за замовчуванням.
  factory Book.placeholder() {
    return Book(
      defaultPlaceholderAuthor,
      defaultPlaceholderTitle,
      minPublicationYear,
      minPageCount,
      BookGenre.other,
      DateTime(minPublicationYear),
    );
  }

  /// Безпечно розбирає CSV-рядок [line], повертаючи запис із результатом або помилкою.
  static ({Book? book, String? error}) tryFromCsv(String line) {
    try {
      return (book: Book.fromCsv(line), error: null);
    } on FormatException catch (exception) {
      return (book: null, error: exception.message);
    }
  }

  /// Повертає поточний розмір внутрішнього кешу книг.
  static int get cacheSize => _cache.length;

  /// Очищає внутрішній кеш книг.
  static void clearCache() => _cache.clear();

  @override
  String get id => '${author.trim()}_${title.trim()}_$year';

  /// Вік видання книги у роках станом на поточний рік.
  int get editionAgeYears => maxPublicationYear - year;

  /// Ознака об'ємної книги (від [largeBookPagesThreshold] сторінок).
  bool get isLargeVolume => pages >= largeBookPagesThreshold;

  /// Орієнтовний час прочитання книги у годинах.
  double get estimatedReadingHours => pages / averagePagesPerHour;

  @override
  String toString() {
    return 'Book(author: $author, title: "$title", year: $year, '
        'pages: $pages, genre: ${genre.titleUk}, readDate: ${readDate.toIsoDateOnly()})';
  }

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

/// Другий клас ієрархії (аудіокнига), що використовує домішку [CitationFormatter].
class AudioBook extends LibraryEntry
    with CitationFormatter
    implements Identifiable {
  @override
  final String author;

  @override
  final String title;

  @override
  final int year;

  /// Диктор аудіокниги.
  final String narrator;

  /// Тривалість аудіокниги у хвилинах.
  final int durationMinutes;

  /// Створює незмінний екземпляр аудіокниги.
  const AudioBook({
    required this.author,
    required this.title,
    required this.year,
    required this.narrator,
    required this.durationMinutes,
  });

  @override
  String get id => 'audio_${author.trim()}_${title.trim()}_$year';

  @override
  String toString() {
    return 'AudioBook(${formatCitation()}, диктор: $narrator, $durationMinutes хв)';
  }
}

/// Запечатана ієрархія станів читання книги.
sealed class ReadingStatus {
  /// Створює стан читання.
  const ReadingStatus();

  /// Поліморфний метод текстового опису поточного стану.
  String describeStatus();
}

/// Стан книги, запланованої до прочитання.
final class PlannedReading extends ReadingStatus {
  /// Рівень пріоритету у списку читання (1 — найвищий).
  final int priority;

  /// Створює стан запланованої книги.
  const PlannedReading({required this.priority});

  @override
  String describeStatus() => 'Заплановано (пріоритет #$priority)';
}

/// Стан книги, яка зараз перебуває у процесі читання.
final class InProgressReading extends ReadingStatus {
  /// Поточна прочитана сторінка.
  final int currentPage;

  /// Загальна кількість сторінок у книзі.
  final int totalPages;

  /// Створює стан активного читання книги.
  const InProgressReading({
    required this.currentPage,
    required this.totalPages,
  });

  @override
  String describeStatus() {
    final double percent = totalPages > 0
        ? (currentPage / totalPages) * 100
        : 0.0;
    return 'Читаю зараз: $currentPage з $totalPages стор. (${percent.toStringAsFixed(0)}%)';
  }
}

/// Стан повністю прочитаної книги.
final class CompletedReading extends ReadingStatus {
  /// Оцінка читача за п'ятибальною шкалою.
  final double rating;

  /// Дата завершення читання.
  final DateTime finishedDate;

  /// Створює стан прочитаної книги.
  const CompletedReading({required this.rating, required this.finishedDate});

  @override
  String describeStatus() =>
      'Прочитано ${finishedDate.toIsoDateOnly()} (оцінка: ${rating.toStringAsFixed(1)}/5.0)';
}

/// Обчислює числовий індекс уваги до книги через вичерпний `switch`-вираз без `default`.
int calculateStatusPriorityScore(ReadingStatus status) {
  return switch (status) {
    PlannedReading(:final int priority) =>
      plannedBaseScore - priority * plannedPriorityMultiplier,
    InProgressReading(:final int currentPage, :final int totalPages) =>
      inProgressBaseScore +
          (totalPages > 0
              ? ((currentPage / totalPages) * inProgressPercentMultiplier)
                    .round()
              : 0),
    CompletedReading() => completedBaseScore,
  };
}

/// Формує рекомендацію щодо книги за допомогою зіставлення зі зразком та охоронця `when`.
String classifyBookInsight(Book book, ReadingStatus status) {
  return switch (status) {
    CompletedReading(:final double rating)
        when rating >= masterpieceMinRating && book.isLargeVolume =>
      'Монументальний шедевр (${book.pages} стор., оцінка $rating)',
    CompletedReading(:final double rating)
        when rating >= recommendedMinRating =>
      'Рекомендована книга (оцінка $rating)',
    CompletedReading() => 'Прочитано для ознайомлення',
    InProgressReading(:final int currentPage, :final int totalPages)
        when totalPages > 0 && currentPage / totalPages >= halfProgressRatio =>
      'Понад половину позаду ($currentPage/$totalPages стор.)',
    InProgressReading() => 'На початковому етапі читання',
    PlannedReading(:final int priority) when priority == topReadingPriority =>
      'Першочергова книга у списку',
    PlannedReading() => 'У черзі на майбутнє',
  };
}

/// Узагальнене сховище сутностей, що реалізують інтерфейс [Identifiable].
class LibraryRepository<T extends Identifiable> {
  final Map<String, T> _items = <String, T>{};

  /// Додає або оновлює сутність [item] у сховищі за її ідентифікатором.
  void add(T item) {
    _items[item.id] = item;
  }

  /// Додає всі елементи з колекції [entries] до сховища.
  void addAll(Iterable<T> entries) {
    for (final T item in entries) {
      add(item);
    }
  }

  /// Шукає сутність за ідентифікатором [id] або повертає `null`.
  T? findById(String id) => _items[id];

  /// Видаляє сутність за ідентифікатором [id] та повертає видалений елемент.
  T? removeById(String id) => _items.remove(id);

  /// Повертає всі елементи сховища, які задовольняють предикат [test].
  Iterable<T> where(bool Function(T item) test) => _items.values.where(test);

  /// Групує елементи сховища за ключем, обчисленим функцією [keySelector].
  Map<K, List<T>> groupBy<K>(K Function(T item) keySelector) {
    final Map<K, List<T>> grouped = <K, List<T>>{};
    for (final T item in _items.values) {
      grouped.putIfAbsent(keySelector(item), () => <T>[]).add(item);
    }
    return grouped;
  }

  /// Усі збережені елементи сховища.
  Iterable<T> get values => _items.values;

  /// Кількість елементів у сховищі.
  int get length => _items.length;
}

/// Обчислює зведені показники каталогу книг та повертає їх у вигляді запису (`Record`).
({int totalBooks, int totalPages, double averagePages, Book? longestBook})
summarizeCatalog(Iterable<Book> books) {
  final List<Book> list = books.toList();
  if (list.isEmpty) {
    return (totalBooks: 0, totalPages: 0, averagePages: 0.0, longestBook: null);
  }

  final int totalPages = list
      .map((Book book) => book.pages)
      .fold<int>(0, (int sum, int pages) => sum + pages);
  final Book longestBook = list.fold<Book>(
    list.first,
    (Book best, Book current) => current.pages > best.pages ? current : best,
  );

  return (
    totalBooks: list.length,
    totalPages: totalPages,
    averagePages: totalPages / list.length,
    longestBook: longestBook,
  );
}

/// Перевіряє поведінку двох рівних за значенням об'єктів [Book] у множині [Set].
int verifySetUniqueness(Book sample) {
  final Book clone = Book(
    sample.author,
    sample.title,
    sample.year,
    sample.pages,
    sample.genre,
    sample.readDate,
  );
  final Set<Book> uniqueBooks = <Book>{sample, clone};
  return uniqueBooks.length;
}

/// Формує підсумковий звіт про роботу об'єктно-орієнтованої моделі бібліотеки.
String buildOopLibraryReport(List<String> csvLines, {DateTime? referenceDate}) {
  final DateTime current = referenceDate ?? DateTime.now();
  final StringBuffer buffer = StringBuffer();
  final String divider = reportDividerChar * reportDividerWidth;

  final LibraryRepository<Book> bookRepository = LibraryRepository<Book>();
  final List<String> parseErrors = <String>[];

  Book.clearCache();

  for (final String line in csvLines) {
    final (:Book? book, :String? error) = Book.tryFromCsv(line);
    if (book == null) {
      parseErrors.add(error ?? 'Невідома помилка розбору CSV');
      continue;
    }
    final Book cachedBook = Book.cached(
      author: book.author,
      title: book.title,
      year: book.year,
      pages: book.pages,
      genre: book.genre,
      readDate: book.readDate,
    );
    bookRepository.add(cachedBook);
  }

  final (
    :int totalBooks,
    :int totalPages,
    :double averagePages,
    :Book? longestBook,
  ) = summarizeCatalog(
    bookRepository.values,
  );

  buffer.writeln(divider);
  buffer.writeln('ОБ’ЄКТНО-ОРІЄНТОВАНИЙ ЗВІТ «ДОМАШНЯ БІБЛІОТЕКА» (ЛР 2)');
  buffer.writeln(divider);
  buffer.writeln('Успішно завантажено книг у репозиторій: $totalBooks');
  buffer.writeln(
    'Екземплярів у фабричному кеші Book.cached: ${Book.cacheSize}',
  );
  buffer.writeln('Помилок розбору CSV: ${parseErrors.length}');
  buffer.writeln();

  buffer.writeln('1. ПОМИЛКИ РОЗБОРУ CSV ЧЕРЕЗ Book.fromCsv:');
  for (final String err in parseErrors) {
    buffer.writeln('  • $err');
  }
  buffer.writeln();

  buffer.writeln('2. АГРЕГАЦІЯ КАТАЛОГУ (ДЕСТРУКТУРИЗАЦІЯ RECORD):');
  buffer.writeln('  Загальна кількість сторінок: $totalPages');
  buffer.writeln(
    '  Середній обсяг книги: ${averagePages.toStringAsFixed(1)} стор.',
  );
  if (longestBook != null) {
    final int setCount = verifySetUniqueness(longestBook);
    buffer.writeln(
      '  Найбільша книга: ${longestBook.formatCitation()} — ${longestBook.pages} стор. '
      '(~${longestBook.estimatedReadingHours.toStringAsFixed(1)} год читання)',
    );
    buffer.writeln(
      '  Перевірка Set<Book> для двох однакових об’єктів: розмір = $setCount',
    );
  }
  buffer.writeln();

  buffer.writeln('3. ГРУПУВАННЯ ЗА ЖАНРАМИ (ENUM З ПОЛЯМИ ТА МЕТОДАМИ):');
  final Map<BookGenre, List<Book>> byGenre = bookRepository.groupBy(
    (Book book) => book.genre,
  );
  byGenre.forEach((BookGenre genre, List<Book> genreBooks) {
    final int genrePages = genreBooks
        .map((Book item) => item.pages)
        .fold<int>(0, (int sum, int pages) => sum + pages);
    buffer.writeln(
      '  ${genre.formatBadge()}$defaultColumnSeparator'
      '${genreBooks.length} кн.$defaultColumnSeparator$genrePages стор.',
    );
  });
  buffer.writeln();

  buffer.writeln(
    '4. ЗАПЕЧАТАНА ІЄРАРХІЯ ReadingStatus ТА ЗІСТАВЛЕННЯ ЗІ ЗРАЗКОМ (when):',
  );
  final List<Book> sampleBooks = bookRepository.values.take(3).toList();
  if (sampleBooks.length == 3) {
    final List<(Book, ReadingStatus)> trackedItems = <(Book, ReadingStatus)>[
      (
        sampleBooks[0],
        CompletedReading(rating: 4.8, finishedDate: sampleBooks[0].readDate),
      ),
      (
        sampleBooks[1],
        InProgressReading(currentPage: 160, totalPages: sampleBooks[1].pages),
      ),
      (sampleBooks[2], const PlannedReading(priority: topReadingPriority)),
    ];

    for (final (Book book, ReadingStatus status) in trackedItems) {
      final int score = calculateStatusPriorityScore(status);
      final String insight = classifyBookInsight(book, status);
      buffer.writeln(
        '  • ${book.formatCitation(maskAuthor: true)}: ${status.describeStatus()} | '
        'індекс=$score | $insight',
      );
    }
  }
  buffer.writeln();

  buffer.writeln(
    '5. ДОМІШКА CitationFormatter У ДРУГОМУ КЛАСІ ІЄРАРХІЇ (AudioBook):',
  );
  const AudioBook sampleAudio = AudioBook(
    author: 'Герберт Ф.',
    title: 'Дюна (аудіоверсія)',
    year: 2021,
    narrator: 'Коваленко О.',
    durationMinutes: 1260,
  );
  final Book fallbackBook = Book.placeholder();
  buffer.writeln('  • $sampleAudio');
  buffer.writeln(
    '  • Резервний екземпляр Book.placeholder(): ${fallbackBook.formatCitation()} '
    '(вік видання: ${fallbackBook.editionAgeYears} р., прочитано ${fallbackBook.readDate.daysElapsedUntil(current)} дн. тому)',
  );
  buffer.writeln(divider);

  return buffer.toString();
}
