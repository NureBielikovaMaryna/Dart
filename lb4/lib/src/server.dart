/// HTTP-сервіс предметної області «Домашня бібліотека» на базі пакета `shelf`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'models.dart';
import 'storage.dart';

/// Заголовок відповіді JSON із кодуванням UTF-8.
const Map<String, String> jsonUtf8Headers = <String, String>{
  'content-type': 'application/json; charset=utf-8',
};

/// Створює проміжний обробник (Middleware) для журналювання вхідних HTTP-запитів.
Middleware createRequestLoggerMiddleware({
  void Function(String message)? logSink,
}) {
  final void Function(String message) writeLog =
      logSink ?? (String message) => stdout.writeln(message);

  return (Handler innerHandler) {
    return (Request request) async {
      final Stopwatch watch = Stopwatch()..start();
      final Response response = await innerHandler(request);
      watch.stop();
      writeLog(
        '[HTTP] ${request.method} /${request.url.path} '
        '-> ${response.statusCode} (${watch.elapsedMilliseconds} мс)',
      );
      return response;
    };
  };
}

/// Будує HTTP-обробник сервісу бібліотеки з маршрутами `GET /books`, `GET /books/<id>` та `POST /books`.
Handler buildLibraryHandler(
  LibraryRepository<Book> repository, {
  JsonBookStorage? storage,
  void Function(String message)? logSink,
}) {
  final Router router = Router();

  // Маршрут 1: отримання переліку книг із підтримкою фільтрації (?genre=...&minPages=...)
  router.get('/books', (Request request) {
    final String? genreParam = request.url.queryParameters['genre'];
    final String? minPagesParam = request.url.queryParameters['minPages'];

    Iterable<Book> items = repository.all;

    if (genreParam != null && genreParam.trim().isNotEmpty) {
      final BookGenre targetGenre = BookGenre.fromNameOrLabel(genreParam);
      items = items.where((Book book) => book.genre == targetGenre);
    }

    if (minPagesParam != null && minPagesParam.trim().isNotEmpty) {
      final int? minPages = int.tryParse(minPagesParam);
      if (minPages == null) {
        return Response(
          HttpStatus.badRequest,
          body: jsonEncode(<String, String>{
            'error': 'Параметр запиту minPages має бути цілим числом',
          }),
          headers: jsonUtf8Headers,
        );
      }
      items = items.where((Book book) => book.pages >= minPages);
    }

    final List<Map<String, Object?>> payload = items
        .map((Book book) => book.toJson())
        .toList();

    return Response.ok(jsonEncode(payload), headers: jsonUtf8Headers);
  });

  // Маршрут 2: отримання однієї книги за ідентифікатором (404, якщо відсутня)
  router.get('/books/<id>', (Request request, String id) {
    final String decodedId = Uri.decodeComponent(id);
    final Book? book = repository.findById(decodedId);

    if (book == null) {
      return Response.notFound(
        jsonEncode(<String, String>{
          'error': 'Книгу з ідентифікатором "$decodedId" не знайдено',
        }),
        headers: jsonUtf8Headers,
      );
    }

    return Response.ok(jsonEncode(book.toJson()), headers: jsonUtf8Headers);
  });

  // Маршрут 3: створення нової книги методом POST (400 на некоректне тіло запиту)
  router.post('/books', (Request request) async {
    final String rawBody = await request.readAsString();
    if (rawBody.trim().isEmpty) {
      return Response(
        HttpStatus.badRequest,
        body: jsonEncode(<String, String>{
          'error': 'Тіло POST-запиту не може бути порожнім',
        }),
        headers: jsonUtf8Headers,
      );
    }

    try {
      final Object? decoded = jsonDecode(rawBody);
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('Очікувався JSON-об’єкт з полями книги');
      }

      final Book created = Book.fromJson(decoded);
      repository.add(created);
      if (storage != null) {
        await storage.saveBooks(repository.all);
      }

      return Response(
        HttpStatus.created,
        body: jsonEncode(created.toJson()),
        headers: jsonUtf8Headers,
      );
    } on FormatException catch (exception) {
      return Response(
        HttpStatus.badRequest,
        body: jsonEncode(<String, String>{
          'error': 'Некоректний запит: ${exception.message}',
        }),
        headers: jsonUtf8Headers,
      );
    }
  });

  return const Pipeline()
      .addMiddleware(createRequestLoggerMiddleware(logSink: logSink))
      .addHandler(router.call);
}
