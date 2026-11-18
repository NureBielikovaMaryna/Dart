import 'dart:async';

import 'package:home_library_async/home_library.dart';

/// Точка входу консольного застосунку «Домашня бібліотека» (ЛР 3).
Future<void> main() async {
  const String divider =
      '--------------------------------------------------------------------------';
  print(divider);
  print('АСИНХРОННА ТА ПАРАЛЕЛЬНА ОБРОБКА ДАНИХ «ДОМАШНЯ БІБЛІОТЕКА» (ЛР 3)');
  print(divider);

  // 1. Наповнення асинхронного сховища
  final AsyncLibraryRepository<Book> repository = AsyncLibraryRepository<Book>(
    latency: const Duration(milliseconds: 40),
  );
  final List<Book> initialBooks = sampleCsvBooks.map(Book.fromCsv).toList();
  for (final Book book in initialBooks) {
    await repository.save(book);
  }
  final List<Book> loadedBooks = await repository.loadAll();
  print(
    '1. АСИНХРОННЕ СХОВИЩЕ: збережено та завантажено ${loadedBooks.length} книг.',
  );

  // 2. Демонстрація помилки «забутий await»
  final (:Book? withoutAwaitResult, :Book? withAwaitResult) =
      await demonstrateForgottenAwait(initialBooks.first);
  print(
    '2. ЗАБУТИЙ AWAIT: читання без await -> $withoutAwaitResult; '
    'читання після await -> ${withAwaitResult?.title}',
  );

  // 3. Вимірювання послідовного та одночасного виконання (3 х 500 мс)
  final (:int sequentialMs, :int concurrentMs) =
      await measureSequentialVsConcurrent();
  print(
    '3. STOPWATCH (3 x 500 мс): послідовно = $sequentialMs мс, '
    'одночасно (Future.wait) = $concurrentMs мс',
  );

  // 4. Обробка помилки в групі операцій: Future.wait проти .wait (ParallelWaitError)
  final (:String futureWaitSummary, :String parallelWaitSummary) =
      await compareWaitErrorHandling();
  print('4. ГРУПОВІ ПОМИЛКИ:');
  print('   • $futureWaitSummary');
  print('   • $parallelWaitSummary');

  // 5. Неспіймана асинхронна помилка та try/catch без await
  final (:bool caughtBySyncTryCatch, :String zoneCaughtMessage) =
      await demonstrateUncaughtAsyncError();
  print(
    '5. TRY/CATCH БЕЗ AWAIT: спіймано синхронним try/catch = $caughtBySyncTryCatch '
    '(перехоплено зоною: $zoneCaughtMessage)',
  );

  // 6. Лінивий генератор async* та споживання через await for
  final List<String> lifecycleLogs = <String>[];
  final Stream<Book> lazyStream = repository.watchAll(
    interval: const Duration(milliseconds: 30),
    onLifecycleLog: lifecycleLogs.add,
  );
  print('6. ЛІНИВІСТЬ ASYNC*: логів до підписки = ${lifecycleLogs.length}');
  int streamedBooksCount = 0;
  await for (final Book _ in lazyStream) {
    streamedBooksCount += 1;
  }
  print(
    '   • Після await for: логів = ${lifecycleLogs.length}, '
    'отримано книг = $streamedBooksCount',
  );

  // 7. StreamController: буферизація подій до підписки, listen + cancel, помилка в потоці
  final StreamController<LibraryEvent> eventController =
      StreamController<LibraryEvent>();
  eventController.add(
    const BookAddedEvent(
      bookId: 'b1',
      description: 'Додано «Дюна»',
      pages: 704,
    ),
  );
  eventController.add(
    const BookStatusUpdatedEvent(
      bookId: 'b1',
      description: 'Читання «Дюна»',
      progressPercent: 45,
    ),
  );
  eventController.addError(StateError('Тимчасовий збій синхронізації події'));
  eventController.add(
    const BookAddedEvent(
      bookId: 'b2',
      description: 'Додано «Інтернат»',
      pages: 336,
    ),
  );

  final List<String> receivedEvents = <String>[];
  final List<String> streamErrors = <String>[];
  final Completer<void> streamCompleted = Completer<void>();

  final StreamSubscription<LibraryEvent> subscription = eventController.stream
      .listen(
        (LibraryEvent event) => receivedEvents.add(event.description),
        onError: (Object error) => streamErrors.add(error.toString()),
        onDone: () {
          if (!streamCompleted.isCompleted) {
            streamCompleted.complete();
          }
        },
        cancelOnError: false,
      );

  // Спроба повторної підписки на потік одноразової підписки
  String doubleListenError = '';
  try {
    final StreamSubscription<LibraryEvent> extraSub = eventController.stream
        .listen((LibraryEvent _) {});
    await extraSub.cancel();
  } on StateError catch (error) {
    doubleListenError = error.message;
  }

  await eventController.close();
  await streamCompleted.future;
  await subscription.cancel();

  print(
    '7. STREAMCONTROLLER: отримано подій (з буфера до підписки + після помилки) = '
    '${receivedEvents.length}, помилок = ${streamErrors.length}',
  );
  print('   • Повторна підписка на single-subscription: $doubleListenError');

  // 8. Конвеєр трансформації потоку (where -> map -> take)
  final Stream<LibraryEvent> sourceEvents = Stream<LibraryEvent>.fromIterable(
    <LibraryEvent>[
      const BookRemovedEvent(bookId: 'b0', description: 'Видалено чернетку'),
      const BookAddedEvent(bookId: 'b1', description: 'Чистий код', pages: 464),
      const BookStatusUpdatedEvent(
        bookId: 'b1',
        description: 'Чистий код',
        progressPercent: 80,
      ),
      const BookAddedEvent(
        bookId: 'b2',
        description: 'Три товариші',
        pages: 480,
      ),
    ],
  );
  final List<String> pipelineResult = await buildEventSummaryPipeline(
    sourceEvents,
  ).toList();
  print('8. КОНВЕЄР ПОТОКУ (where -> map -> take): $pipelineResult');

  // 9. Важке обчислення в Isolate.run та перевірка ізоляції глобальної змінної
  final (
    :int syncDurationMs,
    :int isolateDurationMs,
    :int checksum,
    :int globalCounterAfterIsolate,
  ) = await benchmarkIsolateComputation();
  print(
    '9. ISOLATE.RUN: синхронно = $syncDurationMs мс, в ізоляті = $isolateDurationMs мс, '
    'контрольна сума = $checksum',
  );
  print(
    '   • Глобальний лічильник головного ізоляту після Isolate.run = '
    '$globalCounterAfterIsolate (зміна в робочому ізоляті не видима)',
  );
  print(divider);
}
