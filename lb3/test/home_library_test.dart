import 'dart:async';

import 'package:home_library_async/home_library.dart';
import 'package:test/test.dart';

void main() {
  group('AsyncLibraryRepository — асинхронні операції та потік watchAll', () {
    AsyncLibraryRepository<Book> repository = AsyncLibraryRepository<Book>(
      latency: const Duration(milliseconds: 15),
    );
    final Book duneBook = Book.fromCsv(sampleCsvBooks[1]);
    final Book cleanCodeBook = Book.fromCsv(sampleCsvBooks[4]);

    setUp(() {
      repository = AsyncLibraryRepository<Book>(
        latency: const Duration(milliseconds: 15),
      );
    });

    test('зберігає та завантажує книгу за ідентифікатором', () async {
      await repository.save(duneBook);
      final Book? loaded = await repository.load(duneBook.id);

      expect(loaded, equals(duneBook));
    });

    test(
      'повертає null для відсутньої книги та коректно видаляє запис',
      () async {
        await repository.save(duneBook);
        final bool removed = await repository.delete(duneBook.id);
        final Book? afterDelete = await repository.load(duneBook.id);

        expect(removed, isTrue);
        expect(afterDelete, isNull);
      },
    );

    test(
      'генератор watchAll є лінивим і видає книги у правильному порядку',
      () async {
        await repository.save(duneBook);
        await repository.save(cleanCodeBook);

        final List<String> logs = <String>[];
        final Stream<Book> stream = repository.watchAll(
          interval: const Duration(milliseconds: 10),
          onLifecycleLog: logs.add,
        );

        // До початку споживання потоку тіло генератора не виконується
        expect(logs, isEmpty);

        await expectLater(
          stream,
          emitsInOrder(<Matcher>[
            equals(duneBook),
            equals(cleanCodeBook),
            emitsDone,
          ]),
        );
        expect(logs, hasLength(1));
      },
    );
  });

  group('Обробка помилок, потоки подій та Isolate.run', () {
    test(
      'розширення .wait генерує ParallelWaitError із частковими результатами',
      () async {
        const Duration shortDelay = Duration(milliseconds: 15);
        final List<Future<String>> tasks = <Future<String>>[
          fetchBookMetadata('Успіх 1', delay: shortDelay),
          fetchBookMetadata('Збій', delay: shortDelay, shouldFail: true),
          fetchBookMetadata('Успіх 2', delay: shortDelay),
        ];

        await expectLater(
          tasks.wait,
          throwsA(
            isA<ParallelWaitError<List<String?>, List<AsyncError?>>>()
                .having(
                  (ParallelWaitError<List<String?>, List<AsyncError?>> err) =>
                      err.values.whereType<String>().length,
                  'кількість успішних результатів',
                  2,
                )
                .having(
                  (ParallelWaitError<List<String?>, List<AsyncError?>> err) =>
                      err.errors.whereType<AsyncError>().length,
                  'кількість помилок',
                  1,
                ),
          ),
        );
      },
    );

    test(
      'StreamController буферизує події до підписки та підтримує cancel()',
      () async {
        final StreamController<LibraryEvent> controller =
            StreamController<LibraryEvent>();

        controller.add(
          const BookAddedEvent(bookId: '1', description: 'Подія 1', pages: 100),
        );
        controller.add(
          const BookAddedEvent(bookId: '2', description: 'Подія 2', pages: 200),
        );
        controller.add(
          const BookAddedEvent(bookId: '3', description: 'Подія 3', pages: 300),
        );

        final List<String> received = <String>[];
        final Completer<void> firstTwoReceived = Completer<void>();

        final StreamSubscription<LibraryEvent> subscription = controller.stream
            .listen((LibraryEvent event) {
              received.add(event.description);
              if (received.length == 2 && !firstTwoReceived.isCompleted) {
                firstTwoReceived.complete();
              }
            });

        await firstTwoReceived.future;
        await subscription.cancel();
        await controller.close();

        expect(received, equals(<String>['Подія 1', 'Подія 2']));
      },
    );

    test(
      'listen із cancelOnError: false продовжує обробку після помилки',
      () async {
        final StreamController<LibraryEvent> controller =
            StreamController<LibraryEvent>();
        final List<String> events = <String>[];
        final List<Object> errors = <Object>[];
        final Completer<void> doneCompleter = Completer<void>();

        final StreamSubscription<LibraryEvent> subscription = controller.stream
            .listen(
              (LibraryEvent event) => events.add(event.bookId),
              onError: errors.add,
              onDone: doneCompleter.complete,
              cancelOnError: false,
            );

        controller.add(
          const BookAddedEvent(
            bookId: 'b1',
            description: 'Книга 1',
            pages: 120,
          ),
        );
        controller.addError(StateError('Помилка у середині потоку'));
        controller.add(
          const BookAddedEvent(
            bookId: 'b2',
            description: 'Книга 2',
            pages: 240,
          ),
        );
        await controller.close();

        await doneCompleter.future;
        await subscription.cancel();

        expect(events, equals(<String>['b1', 'b2']));
        expect(errors, hasLength(1));
      },
    );

    test(
      'конвеєр buildEventSummaryPipeline фільтрує, форматує та обмежує потік',
      () async {
        final Stream<LibraryEvent> input = Stream<LibraryEvent>.fromIterable(
          <LibraryEvent>[
            const BookRemovedEvent(bookId: 'r1', description: 'Видалена'),
            const BookAddedEvent(bookId: 'a1', description: 'Дюна', pages: 704),
            const BookStatusUpdatedEvent(
              bookId: 'a1',
              description: 'Дюна',
              progressPercent: 50,
            ),
            const BookAddedEvent(
              bookId: 'a2',
              description: 'Інтернат',
              pages: 336,
            ),
          ],
        );

        await expectLater(
          buildEventSummaryPipeline(input, limit: 2),
          emitsInOrder(<Object>[
            '[ДОДАНО] Дюна (704 стор.)',
            '[ПРОГРЕС 50%] Дюна',
            emitsDone,
          ]),
        );
      },
    );

    test('Isolate.run повертає коректний результат і не змінює глобальну змінну головного ізоляту', () async {
      final (
        :int syncDurationMs,
        :int isolateDurationMs,
        :int checksum,
        :int globalCounterAfterIsolate,
      ) = await benchmarkIsolateComputation(
        iterations: 100000,
      );

      expect(checksum, equals(computeHeavyCatalogChecksum(100000)));
      expect(globalCounterAfterIsolate, equals(0));
      expect(syncDurationMs, greaterThanOrEqualTo(0));
      expect(isolateDurationMs, greaterThanOrEqualTo(0));
    });
  });
}
