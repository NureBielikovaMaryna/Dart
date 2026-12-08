# Changelog

## 1.0.0 — 2026-11-21

### Додано
- Канонічну структуру пакета Dart із публічним фасадом `lib/home_library_app.dart` та реалізацією в `lib/src/`.
- Ручну серіалізацію `Book.toJson()` і `Book.fromJson()` з явними приведеннями типів.
- Збереження каталогу у формат JSON (`JsonBookStorage`) та потоковий імпорт CSV через `openRead()`.
- Клієнт зовнішнього REST API Open Library (`OpenLibraryClient`) із обробкою трьох рівнів мережевих відмов.
- Консольний інтерфейс (`args`) із командами `init`, `list`, `import-csv`, `sync` та виведенням помилок у `stderr`.
- HTTP-сервіс на базі `shelf` та `shelf_router` (`GET /books`, `GET /books/<id>`, `POST /books`) із проміжним обробником журналювання запитів.
- Набір із 11 модульних та інтеграційних тестів у `test/home_library_test.dart`.