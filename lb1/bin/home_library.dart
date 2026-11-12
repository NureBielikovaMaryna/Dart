import 'package:home_library/home_library.dart';

/// Точка входу консольного застосунку «Домашня бібліотека» (ЛР 1).
void main() {
  final String report = buildLibraryReport(
    rawLibraryRecords,
    topCount: defaultTopCount,
    ascending: false,
    maskAuthors: true,
  );
  print(report);
}
