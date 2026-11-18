/// Асинхронна та паралельна обробка даних предметної області «Домашня бібліотека» (ЛР 3).
library;

import 'dart:async';
import 'dart:isolate';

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

/// Затримка імітації мережевого або дискового звернення до сховища (мс).
const int defaultStorageDelayMs = 120;

/// Затримка кожної з трьох тестових асинхронних операцій для вимірювання Stopwatch (мс).
const int benchmarkOperationDelayMs = 500;

/// Інтервал видачі елементів генератором `async*` (мс).
const int streamItemIntervalMs = 60;

/// Кількість подій, які відбирає конвеєр трансформації потоку (`take`).
const int pipelineTakeLimit = 2;

/// Кількість ітерацій важкого синхронного обчислення для порівняння з `Isolate.run`.
const int heavyComputationIterations = 45000000;

/// Модуль для обчислення контрольної суми у важкому обчисленні.
const int checksumModulo = 1000000007;

/// Глобальний лічильник у пам'яті головного ізоляту для перевірки ізоляції пам'яті.
int globalAuditCounter = 0;

/// Набір вхідних CSV-рядків для наповнення асинхронного сховища.
const List<String> sampleCsvBooks = <String>[
  'Бредбері Р.;451 градус за Фаренгейтом;1953;256;Фантастика;2025-12-03',
  'Герберт Ф.;Дюна;1965;704;Фантастика;2026-01-18',
  'Кіз Д.;Квіти для Елджернона;1966;312;Драма;2026-02-05',
  'Ремарк Е. М.;Три товариші;1936;480;Класика;2026-02-21',
  'Мартін Р.;Чистий код;2008;464;Програмування;2026-03-14',
  'Жадан С.;Інтернат;2017;336;Проза;2026-06-01',
];

/// Контракт сутності, яка має унікальний рядковий ідентифікатор.
abstract interface class Identifiable {
  /// Унікальний ідентифікатор сутності.
  String get id;
}

/// Перелічення жанрів книг із українською назвою.
enum BookGenre {
  scienceFiction('Фантастика'),
  drama('Драма'),
  classics('Класика'),
  prose('Проза'),
  programming('Програмування'),
  other('Інше');

  /// Локалізована назва жанру.
  final String titleUk;

  /// Створює елемент перелічення [BookGenre].
  const BookGenre(this.titleUk);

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
}

/// Незмінна сутність книги предметної області «Домашня бібліотека».
class Book(
  final String author,
  final String title,
  final int year,
  final int pages,
  final BookGenre genre,
  final DateTime readDate,
) implements Identifiable {
  /// Розбирає один CSV-рядок [line] у незмінний екземпляр [Book].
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

    final int? parsedYear = int.tryParse(parts[2]);
    final int? parsedPages = int.tryParse(parts[3]);
    final DateTime? parsedDate = DateTime.tryParse(parts[5]);

    if (parts[0].isEmpty || parts[1].isEmpty) {
      throw FormatException('Порожній автор або назва у рядку "$line"');
    }
    if (parsedYear == null ||
        parsedYear < minPublicationYear ||
        parsedYear > maxPublicationYear) {
      throw FormatException('Некоректний рік "${parts[2]}"');
    }
    if (parsedPages == null ||
        parsedPages < minPageCount ||
        parsedPages > maxPageCount) {
      throw FormatException('Некоректна кількість сторінок "${parts[3]}"');
    }
    if (parsedDate == null) {
      throw FormatException('Некоректна дата "${parts[5]}"');
    }

    return Book(
      parts[0],
      parts[1],
      parsedYear,
      parsedPages,
      BookGenre.fromLabel(parts[4]),
      parsedDate,
    );
  }

  @override
  String get id => '${author.trim()}_${title.trim()}_$year';

  @override
  String toString() => '$author — «$title» ($year р., $pages стор.)';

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

/// Запечатана ієрархія подій домашньої бібліотеки для потокової обробки.
sealed class LibraryEvent {
  /// Ідентифікатор книги, якої стосується подія.
  final String bookId;

  /// Короткий текстовий опис події.
  final String description;

  /// Створює подію бібліотеки.
  const LibraryEvent({required this.bookId, required this.description});
}

/// Подія додавання нової книги до бібліотеки.
final class BookAddedEvent extends LibraryEvent {
  /// Кількість сторінок доданої книги.
  final int pages;

  /// Створює подію додавання книги.
  const BookAddedEvent({
    required super.bookId,
    required super.description,
    required this.pages,
  });
}

/// Подія оновлення статусу читання книги.
final class BookStatusUpdatedEvent extends LibraryEvent {
  /// Новий прогрес читання у відсотках.
  final int progressPercent;

  /// Створює подію зміни прогресу читання.
  const BookStatusUpdatedEvent({
    required super.bookId,
    required super.description,
    required this.progressPercent,
  });
}

/// Подія видалення книги зі сховища.
final class BookRemovedEvent extends LibraryEvent {
  /// Створює подію видалення книги.
  const BookRemovedEvent({required super.bookId, required super.description});
}

/// Асинхронне сховище сутностей предметної області з імітацією затримок.
class AsyncLibraryRepository<T extends Identifiable> {
  final Map<String, T> _items = <String, T>{};

  /// Тривалість штучної затримки для операцій читання/запису.
  final Duration latency;

  /// Створює асинхронне сховище із заданою затримкою [latency].
  AsyncLibraryRepository({
    this.latency = const Duration(milliseconds: defaultStorageDelayMs),
  });

  /// Асинхронно зберігає або оновлює сутність [item] у сховищі.
  Future<void> save(T item) async {
    await Future<void>.delayed(latency);
    _items[item.id] = item;
  }

  /// Асинхронно завантажує сутність за ідентифікатором [id] або повертає `null`.
  Future<T?> load(String id) async {
    await Future<void>.delayed(latency);
    return _items[id];
  }

  /// Асинхронно видаляє сутність за ідентифікатором [id].
  Future<bool> delete(String id) async {
    await Future<void>.delayed(latency);
    return _items.remove(id) != null;
  }

  /// Асинхронно повертає незмінний список усіх збережених сутностей.
  Future<List<T>> loadAll() async {
    await Future<void>.delayed(latency);
    return List<T>.unmodifiable(_items.values);
  }

  /// Лінивий генератор `async*`, який видає сутності по одній із заданим інтервалом.
  Stream<T> watchAll({
    Duration interval = const Duration(milliseconds: streamItemIntervalMs),
    void Function(String message)? onLifecycleLog,
  }) async* {
    onLifecycleLog?.call(
      'Генератор watchAll розпочав виконання після підписки',
    );
    final List<T> snapshot = List<T>.of(_items.values);
    for (final T item in snapshot) {
      await Future<void>.delayed(interval);
      yield item;
    }
  }
}

/// Імітує повільний асинхронний запит метаданих книги.
Future<String> fetchBookMetadata(
  String label, {
  Duration delay = const Duration(milliseconds: benchmarkOperationDelayMs),
  bool shouldFail = false,
}) async {
  await Future<void>.delayed(delay);
  if (shouldFail) {
    throw StateError('Помилка отримання метаданих для «$label»');
  }
  return 'Метадані: $label';
}

/// Порівнює час послідовного (`await`) та одночасного (`Future.wait`) виконання 3 операцій по 500 мс.
Future<({int sequentialMs, int concurrentMs})>
measureSequentialVsConcurrent() async {
  final Stopwatch sequentialWatch = Stopwatch()..start();
  await fetchBookMetadata('Книга 1');
  await fetchBookMetadata('Книга 2');
  await fetchBookMetadata('Книга 3');
  sequentialWatch.stop();

  final Stopwatch concurrentWatch = Stopwatch()..start();
  await Future.wait<String>(<Future<String>>[
    fetchBookMetadata('Книга 1'),
    fetchBookMetadata('Книга 2'),
    fetchBookMetadata('Книга 3'),
  ]);
  concurrentWatch.stop();

  return (
    sequentialMs: sequentialWatch.elapsedMilliseconds,
    concurrentMs: concurrentWatch.elapsedMilliseconds,
  );
}

/// Демонструє різницю між викликом `save` без `await` та з `await`.
Future<({Book? withoutAwaitResult, Book? withAwaitResult})>
demonstrateForgottenAwait(Book book) async {
  // Запис триває 150 мс, а швидке читання — 20 мс.
  final AsyncLibraryRepository<Book> repoWithoutAwait =
      AsyncLibraryRepository<Book>(latency: const Duration(milliseconds: 20));

  // Навмисно запускаємо повільне збереження без await.
  unawaited(
    Future<void>.delayed(const Duration(milliseconds: 150))
        .then((_) => repoWithoutAwait.save(book)),
  );
  // Читання завершується через 20 мс — до того, як запис завершиться, тому повертає null.
  final Book? immediateRead = await repoWithoutAwait.load(book.id);

  final AsyncLibraryRepository<Book> repoWithAwait =
      AsyncLibraryRepository<Book>(latency: const Duration(milliseconds: 40));
  await repoWithAwait.save(book);
  final Book? awaitedRead = await repoWithAwait.load(book.id);

  return (withoutAwaitResult: immediateRead, withAwaitResult: awaitedRead);
}

/// Порівнює обробку помилки однієї з 3 одночасних операцій через `Future.wait` та `.wait`.
Future<({String futureWaitSummary, String parallelWaitSummary})>
compareWaitErrorHandling() async {
  const Duration fastDelay = Duration(milliseconds: 60);

  String futureWaitSummary = '';
  try {
    await Future.wait<String>(<Future<String>>[
      fetchBookMetadata('Дюна', delay: fastDelay),
      fetchBookMetadata(
        'Пошкоджений запис',
        delay: fastDelay,
        shouldFail: true,
      ),
      fetchBookMetadata('Інтернат', delay: fastDelay),
    ]);
  } on StateError catch (error) {
    futureWaitSummary =
        'Future.wait перервався на першій помилці (${error.message}); успішні результати втрачено';
  }

  String parallelWaitSummary = '';
  try {
    await <Future<String>>[
      fetchBookMetadata('Дюна', delay: fastDelay),
      fetchBookMetadata(
        'Пошкоджений запис',
        delay: fastDelay,
        shouldFail: true,
      ),
      fetchBookMetadata('Інтернат', delay: fastDelay),
    ].wait;
  } on ParallelWaitError<List<String?>, List<AsyncError?>> catch (error) {
    final int succeededCount = error.values
        .where((String? item) => item != null)
        .length;
    final int failedCount = error.errors
        .where((AsyncError? item) => item != null)
        .length;
    parallelWaitSummary =
        'ParallelWaitError зберіг $succeededCount успішних результатів та $failedCount помилку: ${error.values}';
  }

  return (
    futureWaitSummary: futureWaitSummary,
    parallelWaitSummary: parallelWaitSummary,
  );
}

/// Доводить, що `try/catch` навколо виклику без `await` не перехоплює асинхронну помилку.
Future<({bool caughtBySyncTryCatch, String zoneCaughtMessage})>
demonstrateUncaughtAsyncError() async {
  bool caughtBySyncTryCatch = false;
  final Completer<String> zoneErrorCompleter = Completer<String>();

  runZonedGuarded(
    () {
      try {
        // Виклик без await: функція одразу повертає неповний Future,
        // тому синхронний блок try/catch завершується до виникнення помилки.
        unawaited(
          fetchBookMetadata(
            'Асинхронний збій',
            delay: const Duration(milliseconds: 30),
            shouldFail: true,
          ),
        );
      } on Object {
        caughtBySyncTryCatch = true;
      }
    },
    (Object error, StackTrace stackTrace) {
      if (!zoneErrorCompleter.isCompleted) {
        zoneErrorCompleter.complete(error.toString());
      }
    },
  );

  final String zoneCaughtMessage = await zoneErrorCompleter.future;
  return (
    caughtBySyncTryCatch: caughtBySyncTryCatch,
    zoneCaughtMessage: zoneCaughtMessage,
  );
}

/// Перетворює потік подій бібліотеки конвеєром `where` -> `map` -> `take`.
Stream<String> buildEventSummaryPipeline(
  Stream<LibraryEvent> source, {
  int limit = pipelineTakeLimit,
}) {
  return source
      .where((LibraryEvent event) => event is! BookRemovedEvent)
      .map(
        (LibraryEvent event) => switch (event) {
          BookAddedEvent(:final String description, :final int pages) =>
            '[ДОДАНО] $description ($pages стор.)',
          BookStatusUpdatedEvent(
            :final String description,
            :final int progressPercent,
          ) =>
            '[ПРОГРЕС $progressPercent%] $description',
          BookRemovedEvent(:final String description) =>
            '[ВИДАЛЕНО] $description',
        },
      )
      .take(limit);
}

/// Важке синхронне обчислення контрольної суми каталогу (імітація індексації мільйонів записів).
int computeHeavyCatalogChecksum(int iterations) {
  // Спроба змінити глобальну змінну: усередині Isolate.run зміниться лише копія
  // у пам'яті робочого ізоляту, а значення в головному ізоляті залишиться незмінним.
  globalAuditCounter += 1;

  int accumulator = 17;
  for (int i = 1; i <= iterations; i++) {
    accumulator = ((accumulator * 31) + (i ^ (i >> 3))) % checksumModulo;
  }
  return accumulator;
}

/// Порівнює виконання важкого обчислення у головному ізоляті та в `Isolate.run`.
Future<
  ({
    int syncDurationMs,
    int isolateDurationMs,
    int checksum,
    int globalCounterAfterIsolate,
  })
>
benchmarkIsolateComputation({
  int iterations = heavyComputationIterations,
}) async {
  globalAuditCounter = 0;

  // 1. Винесення в окремий ізолят через Isolate.run
  final Stopwatch isolateWatch = Stopwatch()..start();
  final int isolateChecksum = await Isolate.run<int>(
    () => computeHeavyCatalogChecksum(iterations),
  );
  isolateWatch.stop();
  final int counterAfterWorker = globalAuditCounter;

  // 2. Синхронний запуск у головному ізоляті
  final Stopwatch syncWatch = Stopwatch()..start();
  final int syncChecksum = computeHeavyCatalogChecksum(iterations);
  syncWatch.stop();

  assert(isolateChecksum == syncChecksum);

  return (
    syncDurationMs: syncWatch.elapsedMilliseconds,
    isolateDurationMs: isolateWatch.elapsedMilliseconds,
    checksum: isolateChecksum,
    globalCounterAfterIsolate: counterAfterWorker,
  );
}
