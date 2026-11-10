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
