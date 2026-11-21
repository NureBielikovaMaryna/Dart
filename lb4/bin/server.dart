import 'dart:io';

import 'package:home_library_app/home_library_app.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Точка входу HTTP-сервісу «Домашня бібліотека» на базі пакета `shelf` (ЛР 4).
Future<void> main(List<String> args) async {
  final String dataDir = args.isNotEmpty ? args.first : 'data';
  final JsonBookStorage storage = JsonBookStorage(
    filePath: p.join(dataDir, 'library.json'),
  );
  final LibraryRepository<Book> repository = LibraryRepository<Book>();

  List<Book> initialBooks = await storage.loadBooks();
  if (initialBooks.isEmpty) {
    initialBooks = defaultSeedBooks();
    await storage.saveBooks(initialBooks);
  }
  repository.addAll(initialBooks);

  final Handler handler = buildLibraryHandler(repository, storage: storage);

  final HttpServer server = await shelf_io.serve(
    handler,
    InternetAddress.loopbackIPv4,
    8080,
  );
  stdout.writeln(
    'HTTP-сервіс «Домашня бібліотека» запущено на http://${server.address.host}:${server.port}',
  );
}
