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

