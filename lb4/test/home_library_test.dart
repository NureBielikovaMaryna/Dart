import 'dart:convert';
import 'dart:io';

import 'package:home_library_app/home_library_app.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  group('1. Серіалізація JSON та модель Book', () {
    test('toJson та fromJson коректно відновлюють об’єкт книги', () {
      final Book original = Book(
        author: 'Герберт Ф.',
        title: 'Дюна',
        year: 1965,
        pages: 704,
        genre: BookGenre.scienceFiction,
        readDate: DateTime(2026, 1, 18),
      );

      final Map<String, Object?> jsonMap = original.toJson();
      final Book restored = Book.fromJson(jsonMap);

      expect(restored, equals(original));
      expect(restored.id, equals('Герберт Ф._Дюна_1965'));
    });

    test(
      'fromJson генерує FormatException при невірних типах або відсутніх полях',
      () {
        final Map<String, Object?> brokenJson = <String, Object?>{
          'author': 'Автор А.',
          'title': 'Книга',
          'year': 'не-число',
          'pages': 200,
          'genre': 'drama',
          'readDate': '2026-05-01',
        };

        expect(
          () => Book.fromJson(brokenJson),
          throwsA(isA<FormatException>()),
        );
      },
    );
  });

  group('2. Файлове сховище JSON та потоковий імпорт CSV (openRead)', () {
    Directory tempDir = Directory.systemTemp;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('home_library_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('зберігає та завантажує книги у JSON-файл за шляхом p.join', () async {
      final JsonBookStorage storage = JsonBookStorage(
        filePath: p.join(tempDir.path, 'nested', 'library.json'),
      );
      final List<Book> books = defaultSeedBooks();

      await storage.saveBooks(books);
      final List<Book> loaded = await storage.loadBooks();

      expect(loaded, equals(books));
    });

    test('importCsvStream потоково читає файл через openRead() і фіксує помилкові рядки', () async {
      final String csvPath = p.join(tempDir.path, 'books.csv');
      await File(csvPath).writeAsString(
        'Орвелл Дж.;1984;1949;328;Антиутопія;2025-11-12\n'
        'Пошкоджений;Рядок;2020;багато;Драма;2026-01-01\n'
        'Бредбері Р.;451 градус за Фаренгейтом;1953;256;Фантастика;2025-12-03\n',
      );

      final JsonBookStorage storage = JsonBookStorage(
        filePath: p.join(tempDir.path, 'library.json'),
      );
      final ({List<Book> imported, List<String> errors}) result = await storage
          .importCsvStream(csvPath);

      expect(result.imported, hasLength(2));
      expect(result.imported.first.title, equals('1984'));
      expect(result.errors, hasLength(1));
    });
  });

  group('3. Мережевий клієнт OpenLibraryClient (підміна через MockClient)', () {
    test('успішно розбирає відповідь 200 OK у список моделей Book', () async {
      final MockClient mockHttp = MockClient((http.Request request) async {
        expect(request.url.path, equals('/search.json'));
        return http.Response(
          jsonEncode(<String, Object?>{
            'docs': <Map<String, Object?>>[
              <String, Object?>{
                'title': 'The Dart Programming Language',
                'author_name': <String>['Gilad Bracha'],
                'first_publish_year': 2015,
                'number_of_pages_median': 224,
              },
            ],
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });

      final OpenLibraryClient client = OpenLibraryClient(client: mockHttp);
      final List<Book> books = await client.searchBooks('dart');

      expect(books, hasLength(1));
      expect(books.first.title, equals('The Dart Programming Language'));
      expect(books.first.author, equals('Gilad Bracha'));
    });

    test(
      'обробляє 3 рівні відмов: мережевий збій, HTTP 503 та пошкоджений JSON',
      () async {
        // Рівень 1: відсутність з'єднання / ClientException
        final OpenLibraryClient connectionFailClient = OpenLibraryClient(
          client: MockClient((http.Request _) async {
            throw http.ClientException('Connection refused');
          }),
        );
        await expectLater(
          connectionFailClient.searchBooks('dart'),
          throwsA(
            isA<RemoteCatalogException>().having(
              (RemoteCatalogException e) => e.level,
              'рівень помилки',
              NetworkFailureLevel.connection,
            ),
          ),
        );

        // Рівень 2: неуспішний код відповіді (503)
        final OpenLibraryClient statusFailClient = OpenLibraryClient(
          client: MockClient((http.Request _) async {
            return http.Response('Service Unavailable', 503);
          }),
        );
        await expectLater(
          statusFailClient.searchBooks('dart'),
          throwsA(
            isA<RemoteCatalogException>().having(
              (RemoteCatalogException e) => e.level,
              'рівень помилки',
              NetworkFailureLevel.httpStatus,
            ),
          ),
        );

        // Рівень 3: некоректне тіло відповіді (FormatException)
        final OpenLibraryClient payloadFailClient = OpenLibraryClient(
          client: MockClient((http.Request _) async {
            return http.Response('{not-valid-json', 200);
          }),
        );
        await expectLater(
          payloadFailClient.searchBooks('dart'),
          throwsA(
            isA<RemoteCatalogException>().having(
              (RemoteCatalogException e) => e.level,
              'рівень помилки',
              NetworkFailureLevel.invalidPayload,
            ),
          ),
        );
      },
    );
  });

  group('4. Парсер аргументів CLI (package:args)', () {
    test(
      'команди init та list коректно виконуються та фільтрують за жанром',
      () async {
        final Directory tempDir = await Directory.systemTemp.createTemp(
          'cli_test_',
        );
        try {
          final StringBuffer outBuffer = StringBuffer();
          final StringBuffer errBuffer = StringBuffer();

          final int initCode = await runLibraryCli(
            <String>['--data-dir', tempDir.path, 'init'],
            out: outBuffer,
            err: errBuffer,
          );
          expect(initCode, equals(exitSuccess));
          expect(errBuffer.toString(), isEmpty);

          outBuffer.clear();
          final int listCode = await runLibraryCli(
            <String>[
              '--data-dir',
              tempDir.path,
              'list',
              '--genre',
              'Фантастика',
            ],
            out: outBuffer,
            err: errBuffer,
          );
          expect(listCode, equals(exitSuccess));
          expect(outBuffer.toString(), contains('Дюна'));
        } finally {
          await tempDir.delete(recursive: true);
        }
      },
    );

    test(
      'невідома опція повертає код exitUsageError (64) та пише в stderr',
      () async {
        final StringBuffer outBuffer = StringBuffer();
        final StringBuffer errBuffer = StringBuffer();

        final int code = await runLibraryCli(
          <String>['--unknown-flag'],
          out: outBuffer,
          err: errBuffer,
        );

        expect(code, equals(exitUsageError));
        expect(errBuffer.toString(), contains('Помилка аргументів'));
      },
    );
  });

  group('5. HTTP-сервіс на базі shelf та shelf_router', () {
    LibraryRepository<Book> repository = LibraryRepository<Book>();
    final List<String> logs = <String>[];
    Handler handler = buildLibraryHandler(repository, logSink: logs.add);

    setUp(() {
      repository = LibraryRepository<Book>()..addAll(defaultSeedBooks());
      logs.clear();
      handler = buildLibraryHandler(repository, logSink: logs.add);
    });

    test('GET /books підтримує фільтрацію за жанром та логує запит через Middleware', () async {
      final Request request = Request(
        'GET',
        Uri.parse('http://localhost:8080/books?genre=Фантастика'),
      );
      final Response response = await handler(request);

      expect(response.statusCode, equals(200));
      expect(
        response.headers['content-type'],
        equals('application/json; charset=utf-8'),
      );
      final Object? decoded = jsonDecode(await response.readAsString());
      expect(decoded, isA<List<Object?>>());
      expect((decoded as List<Object?>), hasLength(1));
      expect(logs, hasLength(1));
      expect(logs.first, contains('GET /books -> 200'));
    });

    test(
      'GET /books/<id> повертає 200 для наявної книги та 404 для відсутньої',
      () async {
        final String existingId = Uri.encodeComponent('Герберт Ф._Дюна_1965');
        final Response okResponse = await handler(
          Request('GET', Uri.parse('http://localhost:8080/books/$existingId')),
        );
        expect(okResponse.statusCode, equals(200));

        final Response notFoundResponse = await handler(
          Request('GET', Uri.parse('http://localhost:8080/books/unknown_id')),
        );
        expect(notFoundResponse.statusCode, equals(404));
      },
    );

    test(
      'POST /books створює нову книгу (201) та відхиляє некоректний JSON (400)',
      () async {
        final Response createdResponse = await handler(
          Request(
            'POST',
            Uri.parse('http://localhost:8080/books'),
            body: jsonEncode(<String, Object?>{
              'author': 'Франко І. Я.',
              'title': 'Захар Беркут',
              'year': 1883,
              'pages': 240,
              'genre': 'classics',
              'readDate': '2026-09-15',
            }),
          ),
        );
        expect(createdResponse.statusCode, equals(201));
        expect(
          repository.findById('Франко І. Я._Захар Беркут_1883'),
          isNotNull,
        );

        final Response badResponse = await handler(
          Request(
            'POST',
            Uri.parse('http://localhost:8080/books'),
            body: '{"broken": true}',
          ),
        );
        expect(badResponse.statusCode, equals(400));
      },
    );
  });
}
