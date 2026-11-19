/// Публічний фасад пакета «Домашня бібліотека» (ЛР 4).
///
/// Експортує моделі предметної області, файлове сховище JSON, клієнт
/// зовнішнього REST API, парсер аргументів CLI та обробники HTTP-сервісу.
library;

export 'src/cli.dart';
export 'src/models.dart';
export 'src/remote_catalog.dart';
export 'src/server.dart';
export 'src/storage.dart';
