/// Клієнт зовнішнього REST API Open Library із обробкою трьох рівнів відмов.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Базова адреса відкритого пошукового REST API Open Library.
const String defaultOpenLibraryBaseUrl = 'https://openlibrary.org';

/// Рівень мережевої відмови під час обміну даними по HTTP.
enum NetworkFailureLevel {
  /// Відсутність з'єднання, помилка DNS або розрив сокета.
  connection,

  /// Сервер повернув HTTP-статус, відмінний від діапазону 2xx.
  httpStatus,

  /// Некоректний синтаксис JSON або неочікувана структура тіла відповіді.
  invalidPayload,
}

/// Типізований виняток мережевої взаємодії із зовнішнім каталогом книг.
class RemoteCatalogException implements Exception {
  /// Рівень мережевої відмови.
  final NetworkFailureLevel level;

  /// Людинозрозумілий опис помилки.
  final String message;

  /// Код статусу HTTP (якщо відповідь від сервера була отримана).
  final int? statusCode;

  /// Створює екземпляр винятку [RemoteCatalogException].
  const RemoteCatalogException({
    required this.level,
    required this.message,
    this.statusCode,
  });

  @override
  String toString() =>
      'RemoteCatalogException(${level.name}${statusCode != null ? ', HTTP $statusCode' : ''}): $message';
}

/// Клієнт для отримання метаданих книг із зовнішнього REST API Open Library.
class OpenLibraryClient {
  final http.Client? _externalClient;

  /// Базовий URL зовнішнього сервісу.
  final String baseUrl;

  /// Створює клієнт зовнішнього каталогу; [client] може бути підмінений у тестах.
  OpenLibraryClient({
    http.Client? client,
    this.baseUrl = defaultOpenLibraryBaseUrl,
  }) : _externalClient = client;

  /// Виконує GET-запит пошуку книг за запитом [query] та перетворює результат у моделі [Book].
  Future<List<Book>> searchBooks(String query, {int limit = 5}) async {
    final bool ownsClient = _externalClient == null;
    final http.Client client = _externalClient ?? http.Client();

    try {
      final Uri uri = Uri.parse('$baseUrl/search.json').replace(
        queryParameters: <String, String>{
          'q': query,
          'limit': limit.toString(),
          'fields':
              'title,author_name,first_publish_year,number_of_pages_median',
        },
      );

      final http.Response response;
      try {
        response = await client.get(
          uri,
          headers: const <String, String>{
            'accept': 'application/json',
            'user-agent': 'HomeLibraryStudentApp/1.0',
          },
        );
      } on SocketException catch (error) {
        throw RemoteCatalogException(
          level: NetworkFailureLevel.connection,
          message: 'Відсутнє мережеве з’єднання із сервером: ${error.message}',
        );
      } on http.ClientException catch (error) {
        throw RemoteCatalogException(
          level: NetworkFailureLevel.connection,
          message: 'Помилка HTTP-клієнта під час запиту: ${error.message}',
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RemoteCatalogException(
          level: NetworkFailureLevel.httpStatus,
          statusCode: response.statusCode,
          message:
              'Сервер повернув неуспішний код відповіді HTTP ${response.statusCode}',
        );
      }

      try {
        final Object? decoded = jsonDecode(response.body);
        if (decoded is! Map<String, Object?>) {
          throw const FormatException('Очікувався кореневий JSON-об’єкт');
        }
        final Object? docsRaw = decoded['docs'];
        if (docsRaw is! List<Object?>) {
          throw const FormatException('Відсутній масив "docs" у відповіді API');
        }

        final List<Book> books = <Book>[];
        for (final Object? item in docsRaw) {
          if (item is! Map<String, Object?>) {
            continue;
          }
          final String title = (item['title'] as String? ?? '').trim();
          if (title.isEmpty) {
            continue;
          }
          final Object? authorsRaw = item['author_name'];
          final String author =
              (authorsRaw is List<Object?> &&
                  authorsRaw.isNotEmpty &&
                  authorsRaw.first is String)
              ? (authorsRaw.first as String).trim()
              : 'Невідомий автор';

          final int rawYear =
              (item['first_publish_year'] as int?) ?? maxPublicationYear;
          final int validYear = rawYear.clamp(
            minPublicationYear,
            maxPublicationYear,
          );
          final int rawPages = (item['number_of_pages_median'] as int?) ?? 240;
          final int validPages = rawPages.clamp(minPageCount, maxPageCount);

          books.add(
            Book(
              author: author,
              title: title,
              year: validYear,
              pages: validPages,
              genre: BookGenre.programming,
              readDate: DateTime(2026, 11, 20),
            ),
          );
        }
        return books;
      } on FormatException catch (error) {
        throw RemoteCatalogException(
          level: NetworkFailureLevel.invalidPayload,
          message: 'Некоректний JSON у тілі відповіді: ${error.message}',
        );
      } on TypeError catch (error) {
        throw RemoteCatalogException(
          level: NetworkFailureLevel.invalidPayload,
          message: 'Неочікувані типи полів у відповіді API: $error',
        );
      }
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }
}
