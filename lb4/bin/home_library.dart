import 'dart:io';

import 'package:home_library_app/home_library_app.dart';

/// Точка входу консольного застосунку «Домашня бібліотека» (ЛР 4).
Future<void> main(List<String> args) async {
  exitCode = await runLibraryCli(args);
}
