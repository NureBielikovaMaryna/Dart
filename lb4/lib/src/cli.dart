/// Парсер аргументів командного рядка та сценарії роботи консольного застосунку.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart' as p;

import 'models.dart';
import 'remote_catalog.dart';
import 'storage.dart';

/// Код успішного завершення програми.
const int exitSuccess = 0;

/// Код помилки некоректного використання аргументів командного рядка (EX_USAGE).
const int exitUsageError = 64;

/// Код загальної помилки виконання операції.
const int exitRuntimeError = 1;

/// Створює конфігурацію парсера аргументів командного рядка з командами та опціями.
ArgParser buildCliArgParser() {
  final ArgParser root = ArgParser()
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Вивести довідку щодо команд та опцій застосунку.',
    )
    ..addOption(
      'data-dir',
      abbr: 'd',
      defaultsTo: 'data',
      help: 'Каталог зберігання файлу бібліотеки library.json.',
    );

  root.addCommand('init');

  final ArgParser listCommand = ArgParser()
    ..addOption(
      'genre',
      abbr: 'g',
      help: 'Фільтрувати книги за назвою жанру (наприклад, Фантастика).',
    )
    ..addOption(
      'limit',
      abbr: 'l',
      defaultsTo: '10',
      help: 'Максимальна кількість книг для виведення.',
    );
  root.addCommand('list', listCommand);

  final ArgParser importCommand = ArgParser()
    ..addOption(
      'csv-file',
      abbr: 'f',
      help: 'Шлях до великого CSV-файлу для потокового імпорту.',
    );
  root.addCommand('import-csv', importCommand);

  final ArgParser syncCommand = ArgParser()
    ..addOption(
      'query',
      abbr: 'q',
      defaultsTo: 'dart programming',
      help: 'Пошуковий запит до зовнішнього REST API Open Library.',
    )
    ..addOption(
      'limit',
      abbr: 'l',
      defaultsTo: '3',
      help: 'Кількість книг для завантаження з REST API.',
    );
  root.addCommand('sync', syncCommand);

  return root;
}

/// Виконує команду консольного застосунку за аргументами [args] і повертає код завершення.
Future<int> runLibraryCli(
  List<String> args, {
  StringSink? out,
  StringSink? err,
  OpenLibraryClient? remoteClient,
}) async {
  final StringSink stdoutSink = out ?? stdout;
  final StringSink stderrSink = err ?? stderr;
  final ArgParser parser = buildCliArgParser();

  final ArgResults results;
  try {
    results = parser.parse(args);
  } on FormatException catch (exception) {
    stderrSink.writeln(
      'Помилка аргументів командного рядка: ${exception.message}',
    );
    stderrSink.writeln('Використайте --help для перегляду доступних команд.');
    return exitUsageError;
  }

  final ArgResults? command = results.command;
  if (results['help'] as bool || command == null) {
    stdoutSink.writeln('Консольний застосунок «Домашня бібліотека» (ЛР 4)');
    stdoutSink.writeln(
      'Використання: dart run bin/home_library.dart <команда> [опції]',
    );
    stdoutSink.writeln('\nДоступні команди:');
    stdoutSink.writeln(
      '  init        Ініціалізувати сховище library.json стартовими даними',
    );
    stdoutSink.writeln('  list        Вивести список книг (--genre, --limit)');
    stdoutSink.writeln(
      '  import-csv  Потоково імпортувати книги з CSV-файлу (--csv-file)',
    );
    stdoutSink.writeln(
      '  sync        Завантажити книги з REST API Open Library (--query, --limit)',
    );
    stdoutSink.writeln('\nЗагальні опції:');
    stdoutSink.writeln(parser.usage);
    return command == null && !(results['help'] as bool)
        ? exitUsageError
        : exitSuccess;
  }

  final String dataDir = results['data-dir'] as String;
  final JsonBookStorage storage = JsonBookStorage(
    filePath: p.join(dataDir, 'library.json'),
  );

  try {
    switch (command.name) {
      case 'init':
        final List<Book> seed = defaultSeedBooks();
        await storage.saveBooks(seed);
        stdoutSink.writeln(
          'Сховище успішно ініціалізовано (${seed.length} книг) у ${storage.filePath}',
        );
        return exitSuccess;

      case 'list':
        final List<Book> books = await storage.loadBooks();
        final String? genreFilter = command['genre'] as String?;
        final int? limit = int.tryParse(command['limit'] as String);
        if (limit == null || limit <= 0) {
          stderrSink.writeln(
            'Помилка: опція --limit має бути додатним цілим числом.',
          );
          return exitUsageError;
        }

        Iterable<Book> filtered = books;
        if (genreFilter != null && genreFilter.trim().isNotEmpty) {
          final BookGenre targetGenre = BookGenre.fromNameOrLabel(genreFilter);
          filtered = filtered.where((Book book) => book.genre == targetGenre);
        }

        final List<Book> visible = filtered.take(limit).toList();
        stdoutSink.writeln('Знайдено книг: ${visible.length}');
        for (final Book book in visible) {
          stdoutSink.writeln('  • $book');
        }
        return exitSuccess;

      case 'import-csv':
        final String? csvPath = command['csv-file'] as String?;
        if (csvPath == null || csvPath.trim().isEmpty) {
          stderrSink.writeln(
            'Помилка: для команди import-csv обов’язкова опція --csv-file.',
          );
          return exitUsageError;
        }
        final ({List<Book> imported, List<String> errors}) importResult =
            await storage.importCsvStream(csvPath);
        final LibraryRepository<Book> repo = LibraryRepository<Book>()
          ..addAll(await storage.loadBooks())
          ..addAll(importResult.imported);
        await storage.saveBooks(repo.all);

        stdoutSink.writeln(
          'Потоково імпортовано книг: ${importResult.imported.length}, '
          'помилок у рядках: ${importResult.errors.length}',
        );
        for (final String rowError in importResult.errors) {
          stderrSink.writeln('  [CSV] $rowError');
        }
        return exitSuccess;

      case 'sync':
        final String query = command['query'] as String;
        final int? limit = int.tryParse(command['limit'] as String);
        if (limit == null || limit <= 0) {
          stderrSink.writeln(
            'Помилка: опція --limit має бути додатним цілим числом.',
          );
          return exitUsageError;
        }

        final OpenLibraryClient client = remoteClient ?? OpenLibraryClient();
        final List<Book> remoteBooks = await client.searchBooks(
          query,
          limit: limit,
        );
        final LibraryRepository<Book> repo = LibraryRepository<Book>()
          ..addAll(await storage.loadBooks())
          ..addAll(remoteBooks);
        await storage.saveBooks(repo.all);

        stdoutSink.writeln(
          'Синхронізовано з Open Library (${remoteBooks.length} книг). '
          'Усього в бібліотеці: ${repo.length}',
        );
        return exitSuccess;

      default:
        stderrSink.writeln('Невідома команда: ${command.name}');
        return exitUsageError;
    }
  } on RemoteCatalogException catch (exception) {
    stderrSink.writeln('Мережева помилка: $exception');
    return exitRuntimeError;
  } on FileSystemException catch (exception) {
    stderrSink.writeln(
      'Файлова помилка: ${exception.message} (${exception.path})',
    );
    return exitRuntimeError;
  } on FormatException catch (exception) {
    stderrSink.writeln('Помилка формату даних: ${exception.message}');
    return exitRuntimeError;
  }
}
