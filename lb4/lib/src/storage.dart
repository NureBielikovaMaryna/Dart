/// Файлове сховище JSON та потоковий імпорт великих CSV-файлів.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'models.dart';

/// Забезпечує збереження каталогу книг у файл формату JSON та потоковий імпорт CSV.
class JsonBookStorage {
  /// Повний шлях до JSON-файлу сховища, сформований через `package:path`.
  final String filePath;

  /// Створює файлове сховище за вказаним шляхом [filePath].
  JsonBookStorage({required this.filePath});

  /// Зберігає список книг [books] у файл формату JSON з кодуванням UTF-8.
  Future<void> saveBooks(List<Book> books) async {
    final File file = File(filePath);
    await file.parent.create(recursive: true);

    final List<Map<String, Object?>> serialized = books
        .map((Book book) => book.toJson())
        .toList();
    const JsonEncoder encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString('${encoder.convert(serialized)}\n', flush: true);
  }

  /// Завантажує список книг із JSON-файлу; якщо файл відсутній, повертає порожній список.
  Future<List<Book>> loadBooks() async {
    final File file = File(filePath);
    if (!await file.exists()) {
      return <Book>[];
    }

    final String rawContent = await file.readAsString();
    if (rawContent.trim().isEmpty) {
      return <Book>[];
    }

    final Object? decoded = jsonDecode(rawContent);
    if (decoded is! List<Object?>) {
      throw const FormatException(
        'Кореневий елемент JSON-файлу має бути масивом об’єктів',
      );
    }

    final List<Book> books = <Book>[];
    for (final Object? element in decoded) {
      if (element is! Map<String, Object?>) {
        throw const FormatException(
          'Кожен елемент JSON-масиву має бути словником полів книги',
        );
      }
      books.add(Book.fromJson(element));
    }
    return books;
  }

  /// Потоково читає великий CSV-файл [csvPath] через `openRead()` без завантаження цілком у пам'ять.
  Future<({List<Book> imported, List<String> errors})> importCsvStream(
    String csvPath,
  ) async {
    final File file = File(p.normalize(csvPath));
    if (!await file.exists()) {
      throw FileSystemException('CSV-файл не знайдено', file.path);
    }

    final List<Book> imported = <Book>[];
    final List<String> errors = <String>[];

    final Stream<String> lines = file
        .openRead()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    int lineNumber = 0;
    await for (final String rawLine in lines) {
      lineNumber += 1;
      final String trimmed = rawLine.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) {
        continue;
      }
      try {
        imported.add(Book.fromCsv(trimmed));
      } on FormatException catch (exception) {
        errors.add('Рядок $lineNumber: ${exception.message}');
      }
    }

    return (imported: imported, errors: errors);
  }
}
