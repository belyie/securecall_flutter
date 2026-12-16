# SecureCall

Flutter-клиент для звонков и переписки со сквозным шифрованием. Проект в активной разработке: каркас рабочий, слои проведены не везде одинаково строго.

## Архитектура

Логин, контакты и чат идут так: экран → BLoC → use case → интерфейс репозитория → реализация в `data` → Dio.

Доменный слой не зависит от Flutter. Репозитории возвращают `Either<Failure, T>`. Ошибки сети перехватываются в реализациях репозиториев и сворачиваются в `Failure`, в UI сырыми исключениями не попадают.

Код разложен по папкам `lib/domain`, `lib/data`, `lib/presentation`, `lib/core`. Зависимости собираются вручную через GetIt в `lib/core/di/injection_container.dart`.

Пример сценария, где use case сам оркестрирует шаги, а не только прокидывает вызов: `SendVoiceMessageUseCase` — сначала загрузка файла, потом отправка сообщения.

## Где архитектура не доведена

- `UserBloc` ходит в `AuthRemoteDataSource` напрямую, минуя use case и репозиторий.
- `ContactsBloc` разбирает модели из `data`-слоя.
- `KeysUploadService` в `core` зависит от datasource'ов `data`.
- Сборка зависимостей ручная, через GetIt.

Звонки живут отдельно в `lib/features/call`: `CallManager` — синглтон поверх WebRTC и сигналинга, а не цепочка use case.

## Криптография

Модуль `lib/core/crypto`: Double Ratchet, AES-GCM, HKDF. Шифрование медиа для голосовых сообщений тоже опирается на этот модуль.

## Firebase

`android/app/google-services.json` и `ios/Runner/GoogleService-Info.plist` в репозитории — шаблоны с заглушками (`YOUR_API_KEY`, `YOUR_PROJECT_ID` и другие). Реальных ключей Firebase в git нет. Для запуска подставьте свои файлы из консоли Firebase локально, не коммитьте их.

## Как запустить

Нужен Flutter SDK с ограничением из `pubspec.yaml`: `sdk: ^3.5.0`. Бэкенд в этот репозиторий не входит: без своего API и сигналинга чаты и звонки не заработают.

```bash
flutter pub get
flutter run
```

Адрес сервера читается так: `--dart-define` важнее файла `.env`, иначе берутся значения по умолчанию (`localhost`, порт `8443`, HTTPS). Файл `.env` в git не входит. Переменные:

- `SERVER_HOST`
- `SERVER_PORT`
- `USE_HTTPS`

`Firebase.initializeApp()` вызывается при старте. С шаблонами из репозитория инициализация Firebase не проходит: локально нужны настоящие `google-services.json` и `GoogleService-Info.plist` для приложения `com.beliya.securecall`.
