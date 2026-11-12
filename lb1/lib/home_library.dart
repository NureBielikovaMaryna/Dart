/// Модуль предметної області «Домашня бібліотека» для лабораторної роботи 1.
library;

/// Символ-роздільник полів у вхідному CSV-рядку.
const String fieldSeparator = ';';

/// Очікувана кількість полів у записі про книгу.
const int expectedFieldCount = 6;

/// Мінімально допустимий рік видання книги (початок друкарства).
const int minPublicationYear = 1450;

/// Максимально допустимий рік видання книги.
const int maxPublicationYear = 2026;

/// Мінімально допустима кількість сторінок у книзі.
const int minPageCount = 1;

/// Максимально допустима кількість сторінок у книзі.
const int maxPageCount = 10000;

/// Мінімальна довжина прізвища для часткового маскування.
const int minMaskableSurnameLength = 2;

/// Символ для приховування літер прізвища автора.
const String maskSymbol = '*';

/// Кількість записів у топі звіту за замовчуванням.
const int defaultTopCount = 5;

/// Поріг сторінок для фільтрації об'ємних книг за замовчуванням.
const int defaultMinPagesThreshold = 300;

/// Роздільник стовпців у текстовому звіті за замовчуванням.
const String defaultColumnSeparator = ' | ';

/// Символ-заповнювач для розділювальних ліній у звіті.
const String reportDividerChar = '-';

/// Ширина розділювальної лінії у звіті.
const int reportDividerWidth = 72;

/// Назва жанру для пошуку прикладу книги.
const String targetSearchGenre = 'Фантастика';

/// Регулярний вираз з іменованими групами для перевірки формату «Прізвище І. Б.».
final RegExp authorPattern = RegExp(
  r'^(?<surname>[А-ЯІЇЄҐA-Z][а-яіїєґa-zʼ’\-]+)\s+(?<initials>(?:[А-ЯІЇЄҐA-Z]\.\s*)+)$',
);

/// Запис про прочитану книгу у домашній бібліотеці.
typedef Book = ({
  String author,
  String title,
  int year,
  int pages,
  String genre,
  DateTime readDate,
});

/// Результат розбору одного вхідного рядка.
typedef ParseResult = ({Book? book, String? error});

/// Агрегована статистика книг за окремим жанром.
typedef GenreStats = ({int count, int totalPages, double averagePages});

/// Набір вхідних CSV-рядків (містить валідні записи, записи з порушеннями діапазонів та пошкоджені рядки).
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
  // Валідний за типами запис із нестандартним форматом автора та некоректним роком видання.
  'Народна творчість;Літопис стародавній;1200;190;Історія;2026-10-01',
  // Навмисно пошкоджений запис 1: відсутнє поле дати прочитання.
  'Помилковий Автор;Книга без дати;2020;200;Драма',
  // Навмисно пошкоджений запис 2: нечислове значення у кількості сторінок.
  'Сапковський А.;Відьмак;1993;багато;Фентезі;2026-09-01',
  // Навмисно пошкоджений запис 3: некоректний формат дати прочитання.
  'Азімов А.;Фундація;1951;255;Фантастика;не-дата',
];

/// Створює замикання-лічильник, що фіксує кількість викликів під час обробки записів.
///
/// Захоплює локальну змінну [count] із лексичного оточення функції.
int Function() createRecordCounter({int initialValue = 0}) {
  int count = initialValue;
  return () {
    count += 1;
    return count;
  };
}

/// Створює замикання-предикат для відбору книг із кількістю сторінок не менше [minPages].
///
/// Захоплює параметр [minPages] для подальшого використання у конвеєрі `where`.
bool Function(Book) createMinPagesFilter(int minPages) {
  return (Book book) => book.pages >= minPages;
}

/// Розбирає один CSV-рядок [line] у структуру [ParseResult] без використання `try/catch`.
ParseResult parseBookLine(String line) {
  final List<String> parts =
      line.split(fieldSeparator).map((String item) => item.trim()).toList();

  if (parts.length != expectedFieldCount) {
    return (
      book: null,
      error:
          'Очікувалося $expectedFieldCount полів, отримано ${parts.length}: "$line"',
    );
  }

  final String author = parts[0];
  final String title = parts[1];
  final int? year = int.tryParse(parts[2]);
  final int? pages = int.tryParse(parts[3]);
  final String genre = parts[4];
  final DateTime? readDate = DateTime.tryParse(parts[5]);

  if (year == null) {
    return (
      book: null,
      error: 'Нечисловий рік видання "${parts[2]}" у записі "$title"',
    );
  }

  if (pages == null) {
    return (
      book: null,
      error: 'Нечислова кількість сторінок "${parts[3]}" у записі "$title"',
    );
  }

  if (readDate == null) {
    return (
      book: null,
      error: 'Некоректна дата прочитання "${parts[5]}" у записі "$title"',
    );
  }

  return (
    book: (
      author: author,
      title: title,
      year: year,
      pages: pages,
      genre: genre,
      readDate: readDate,
    ),
    error: null,
  );
}

/// Перевіряє діапазони значень полів запису [book] і повертає перелік виявлених порушень.
List<String> validateBook(Book book, {DateTime? referenceDate}) {
  final DateTime current = referenceDate ?? DateTime.now();
  final List<String> violations = <String>[];

  if (book.author.isEmpty) {
    violations.add('Порожнє поле автора');
  } else if (!hasValidAuthorFormat(book.author)) {
    violations.add(
      'Автор "${book.author}" не відповідає формату «Прізвище І. Б.»',
    );
  }

  if (book.title.isEmpty) {
    violations.add('Порожня назва книги');
  }

  if (book.genre.isEmpty) {
    violations.add('Порожній жанр книги');
  }

  if (book.year < minPublicationYear || book.year > maxPublicationYear) {
    violations.add(
      'Рік видання ${book.year} поза межами [$minPublicationYear..$maxPublicationYear]',
    );
  }

  if (book.pages < minPageCount || book.pages > maxPageCount) {
    violations.add(
      'Кількість сторінок ${book.pages} поза межами [$minPageCount..$maxPageCount]',
    );
  }

  if (book.readDate.year < book.year) {
    violations.add(
      'Рік прочитання (${book.readDate.year}) менший за рік видання (${book.year})',
    );
  }

  if (book.readDate.isAfter(current)) {
    violations.add('Дата прочитання не може бути у майбутньому');
  }

  return violations;
}

/// Перевіряє відповідність рядка [author] регулярному виразу [authorPattern].
bool hasValidAuthorFormat(String author) {
  return authorPattern.hasMatch(author.trim());
}

/// Маскує середню частину прізвища автора у рядку [author] за допомогою `replaceAllMapped`.
String maskAuthorSurname(String author) {
  return author.replaceAllMapped(authorPattern, (Match match) {
    if (match is! RegExpMatch) {
      return match.group(0) ?? author;
    }
    final String? surname = match.namedGroup('surname');
    final String? initials = match.namedGroup('initials');
    if (surname == null || initials == null) {
      return match.group(0) ?? author;
    }
    if (surname.length <= minMaskableSurnameLength) {
      return '${surname[0]}$maskSymbol $initials';
    }
    final String hiddenMiddle = maskSymbol * (surname.length - 2);
    return '${surname[0]}$hiddenMiddle${surname[surname.length - 1]} $initials';
  });
}

/// Обчислює вік запису в днях від дати прочитання книги [book] до [referenceDate].
int calculateDaysSinceRead(Book book, {DateTime? referenceDate}) {
  final DateTime current = referenceDate ?? DateTime.now();
  final Duration difference = current.difference(book.readDate);
  return difference.inDays;
}

/// Формує текстові описи книг зі списку [books], що мають не менше [minPages] сторінок.
///
/// Конвеєр обробки: фільтрація через `where` із замиканням -> перетворення через `map`.
List<String> formatLongBooksSummaries(
  List<Book> books, {
  int minPages = defaultMinPagesThreshold,
  bool maskAuthors = true,
  DateTime? referenceDate,
}) {
  final bool Function(Book) isLongBook = createMinPagesFilter(minPages);

  return books.where(isLongBook).map((Book book) {
    final String displayAuthor =
        maskAuthors ? maskAuthorSurname(book.author) : book.author;
    final int daysAgo = calculateDaysSinceRead(
      book,
      referenceDate: referenceDate,
    );
    return '$displayAuthor — «${book.title}» (${book.pages} стор., прочитано $daysAgo дн. тому)';
  }).toList();
}

/// Обчислює сумарну кількість сторінок у списку [books], опціонально фільтруючи за [genre].
///
/// Конвеєр обробки: `where` -> `map` -> `fold`.
int calculateTotalPages(List<Book> books, {String? genre}) {
  return books
      .where((Book book) => genre == null || book.genre == genre)
      .map((Book book) => book.pages)
      .fold<int>(0, (int sum, int pages) => sum + pages);
}

/// Обчислює середню кількість сторінок у списку [books], опціонально фільтруючи за [genre].
double calculateAveragePages(List<Book> books, {String? genre}) {
  final List<int> pageCounts = books
      .where((Book book) => genre == null || book.genre == genre)
      .map((Book book) => book.pages)
      .toList();

  if (pageCounts.isEmpty) {
    return 0.0;
  }

  final int total =
      pageCounts.fold<int>(0, (int sum, int pages) => sum + pages);
  return total / pageCounts.length;
}

/// Знаходить книгу з найбільшою кількістю сторінок у списку [books] через згортання `fold`.
Book? findLongestBook(List<Book> books) {
  if (books.isEmpty) {
    return null;
  }
  return books.fold<Book>(
    books.first,
    (Book longest, Book current) =>
        current.pages > longest.pages ? current : longest,
  );
}

/// Шукає першу книгу вказаного жанру [genre] або повертає резервний запис через `orElse`.
Book findFirstBookByGenre(List<Book> books, String genre) {
  return books.firstWhere(
    (Book book) => book.genre == genre,
    orElse: () => (
      author: 'Невідомий А.',
      title: 'Книгу жанру "$genre" не знайдено',
      year: minPublicationYear,
      pages: 0,
      genre: genre,
      readDate: DateTime(minPublicationYear),
    ),
  );
}

/// Групує список книг [books] за жанром у словник `Map<String, List<Book>>`.
Map<String, List<Book>> groupBooksByGenre(List<Book> books) {
  final Map<String, List<Book>> grouped = <String, List<Book>>{};
  for (final Book book in books) {
    grouped.putIfAbsent(book.genre, () => <Book>[]).add(book);
  }
  return grouped;
}

/// Обчислює агреговану статистику (кількість, суму та середнє сторінок) для кожного жанру.
Map<String, GenreStats> calculateGenreStats(Map<String, List<Book>> grouped) {
  return grouped.map((String genre, List<Book> genreBooks) {
    final int totalPages = genreBooks
        .map((Book book) => book.pages)
        .fold<int>(0, (int sum, int pages) => sum + pages);
    final double averagePages =
        genreBooks.isEmpty ? 0.0 : totalPages / genreBooks.length;
    return MapEntry<String, GenreStats>(genre, (
      count: genreBooks.length,
      totalPages: totalPages,
      averagePages: averagePages,
    ));
  });
}

/// Повертає копію списку [books], відсортовану за кількістю сторінок.
List<Book> sortBooksByPages(List<Book> books, {bool ascending = false}) {
  final List<Book> sorted = List<Book>.of(books);
  sorted.sort((Book a, Book b) {
    final int comparison = a.pages.compareTo(b.pages);
    return ascending ? comparison : -comparison;
  });
  return sorted;
}

/// Повертає копію списку [books], відсортовану за датою прочитання.
List<Book> sortBooksByReadDate(List<Book> books, {bool ascending = false}) {
  final List<Book> sorted = List<Book>.of(books);
  sorted.sort((Book a, Book b) {
    final int comparison = a.readDate.compareTo(b.readDate);
    return ascending ? comparison : -comparison;
  });
  return sorted;
}

/// Формує підсумковий текстовий звіт за сирими записами [rawRecords] із використанням [StringBuffer].
String buildLibraryReport(
  List<String> rawRecords, {
  int topCount = defaultTopCount,
  bool ascending = false,
  String separator = defaultColumnSeparator,
  bool maskAuthors = true,
  DateTime? referenceDate,
}) {
  final DateTime current = referenceDate ?? DateTime.now();
  final StringBuffer buffer = StringBuffer();
  final String divider = reportDividerChar * reportDividerWidth;

  final int Function() nextProcessedCount = createRecordCounter();
  final int Function() nextValidCount = createRecordCounter();

  final List<Book> validBooks = <Book>[];
  final List<String> parseErrors = <String>[];
  final List<String> validationWarnings = <String>[];

  int totalProcessed = 0;
  int totalValid = 0;

  for (final String line in rawRecords) {
    totalProcessed = nextProcessedCount();
    final ParseResult parsed = parseBookLine(line);
    final Book? book = parsed.book;
    final String? error = parsed.error;

    if (book == null) {
      parseErrors.add(error ?? 'Невідома помилка розбору рядка');
      continue;
    }

    final List<String> violations = validateBook(book, referenceDate: current);
    if (violations.isNotEmpty) {
      validationWarnings.add('«${book.title}»: ${violations.join('; ')}');
      continue;
    }

    totalValid = nextValidCount();
    validBooks.add(book);
  }

  buffer.writeln(divider);
  buffer.writeln('ЗВІТ ПРО АНАЛІЗ ДОМАШНЬОЇ БІБЛІОТЕКИ');
  buffer.writeln(divider);
  buffer.writeln('Оброблено рядків (лічильник-замикання): $totalProcessed');
  buffer.writeln('Валідних книг: $totalValid');
  buffer.writeln('Помилок розбору CSV: ${parseErrors.length}');
  buffer.writeln('Порушень валідації: ${validationWarnings.length}');
  buffer.writeln();

  buffer.writeln('1. ПОМИЛКИ РОЗБОРУ ТА ВАЛІДАЦІЇ:');
  for (final String err in parseErrors) {
    buffer.writeln('  [CSV] $err');
  }
  for (final String warn in validationWarnings) {
    buffer.writeln('  [Діапазон/Формат] $warn');
  }
  buffer.writeln();

  final int totalPages = calculateTotalPages(validBooks);
  final double avgPages = calculateAveragePages(validBooks);
  final Book? longestBook = findLongestBook(validBooks);
  final Book sampleGenreBook = findFirstBookByGenre(
    validBooks,
    targetSearchGenre,
  );

  buffer.writeln('2. ЗАГАЛЬНА АГРЕГАЦІЯ:');
  buffer.writeln('  Усього прочитано сторінок: $totalPages');
  buffer
      .writeln('  Середній обсяг книги: ${avgPages.toStringAsFixed(1)} стор.');
  if (longestBook != null) {
    buffer.writeln(
      '  Найбільша книга: «${longestBook.title}» (${longestBook.pages} стор.)',
    );
  }
  buffer.writeln(
    '  Перша книга жанру "$targetSearchGenre": «${sampleGenreBook.title}»',
  );
  buffer.writeln();

  buffer.writeln('3. СТАТИСТИКА ЗА ЖАНРАМИ:');
  final Map<String, List<Book>> grouped = groupBooksByGenre(validBooks);
  final Map<String, GenreStats> stats = calculateGenreStats(grouped);
  stats.forEach((String genre, GenreStats item) {
    buffer.writeln(
      '  $genre$separator${item.count} кн.$separator'
      'сума: ${item.totalPages} стор.$separator'
      'середнє: ${item.averagePages.toStringAsFixed(1)} стор.',
    );
  });
  buffer.writeln();

  final String directionLabel = ascending ? 'за зростанням' : 'за спаданням';
  buffer.writeln(
    '4. ТОП-$topCount КНИГ ЗА КІЛЬКІСТЮ СТОРІНОК ($directionLabel):',
  );
  final List<Book> sortedByPages = sortBooksByPages(
    validBooks,
    ascending: ascending,
  ).take(topCount).toList();

  for (final Book book in sortedByPages) {
    final String authorText =
        maskAuthors ? maskAuthorSurname(book.author) : book.author;
    final int daysAgo = calculateDaysSinceRead(book, referenceDate: current);
    buffer.writeln(
      '  $authorText$separator${book.title}$separator'
      '${book.year} р.$separator${book.pages} стор.$separator'
      '${book.genre}$separator$daysAgo дн. тому',
    );
  }
  buffer.writeln();

  buffer.writeln('5. ОСТАННІ ПРОЧИТАНІ КНИГИ (СОРТУВАННЯ ЗА ДАТОЮ):');
  final List<Book> sortedByDate = sortBooksByReadDate(
    validBooks,
    ascending: false,
  ).take(topCount).toList();

  for (final Book book in sortedByDate) {
    final String formattedDate = book.readDate.toIso8601String().split('T')[0];
    buffer
        .writeln('  $formattedDate$separator${book.author} — «${book.title}»');
  }
  buffer.writeln();

  buffer.writeln(
    '6. КНИГИ ОБСЯГОМ ВІД $defaultMinPagesThreshold СТОРІНОК (КОНВЕЄР WHERE -> MAP):',
  );
  final List<String> longBooks = formatLongBooksSummaries(
    validBooks,
    minPages: defaultMinPagesThreshold,
    maskAuthors: maskAuthors,
    referenceDate: current,
  );
  for (final String summary in longBooks) {
    buffer.writeln('  • $summary');
  }
  buffer.writeln(divider);

  return buffer.toString();
}
