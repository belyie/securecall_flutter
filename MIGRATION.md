# Миграция Flutter приложения на другой компьютер

## Безопасный перенос секретов

### Важно!
В этом проекте секреты (серверные адреса, ключи подписи) **НЕ хранятся в коде**.
Вместо этого используются build-time переменные (`--dart-define`).

## Быстрый старт

### Вариант 1: Если у вас НЕТ секретов (keystore, env файлов)

Просто клонируйте репозиторий и используйте build-time переменные:

```bash
# На MacBook
git clone <repository-url>
cd securecall_flutter
flutter pub get

# Сборка с секретами через --dart-define
flutter build apk \
  --dart-define=SERVER_HOST=thereisresume.mooo.com \
  --dart-define=SERVER_PORT=8443 \
  --dart-define=USE_HTTPS=true \
  --release
```

### Вариант 2: Если у вас ЕСТЬ секреты (keystore, env файлы)

#### Шаг 1: На исходном компьютере (Linux)

```bash
cd securecall_flutter
./scripts/export-secrets.sh
```

Скрипт создаст зашифрованный архив в `.secrets/secrets-export-*.tar.gz.enc`

#### Шаг 2: На MacBook

1. Скопируйте зашифрованный архив на MacBook
2. Клонируйте репозиторий (без секретов):
   ```bash
   git clone <repository-url>
   cd securecall_flutter
   ```
3. Импортируйте секреты:
   ```bash
   ./scripts/import-secrets.sh /path/to/secrets-export-*.tar.gz.enc
   ```
4. Установите зависимости:
   ```bash
   flutter pub get
   ```

## Что переносится

### 1. Android Keystore (если есть)
- `android/app/*.jks` или `*.keystore`
- `android/key.properties`

### 2. Build скрипты (опционально)
- `build-config.sh` (создайте на основе `scripts/build-config.example.sh`)
- `build-scripts/` директория

### 3. Environment файлы (если используются)
- `.env`
- `.env.local`
- `.env.production`

## Ручной перенос (альтернатива)

Если автоматические скрипты не подходят, можно перенести вручную:

### Экспорт на Linux

```bash
cd securecall_flutter
mkdir -p /tmp/securecall-secrets

# Скопируйте секретные файлы (если есть)
cp android/app/*.jks /tmp/securecall-secrets/ 2>/dev/null || true
cp android/app/*.keystore /tmp/securecall-secrets/ 2>/dev/null || true
cp android/key.properties /tmp/securecall-secrets/ 2>/dev/null || true
cp .env* /tmp/securecall-secrets/ 2>/dev/null || true
cp lib/core/constants/config.local.dart /tmp/securecall-secrets/ 2>/dev/null || true
cp -r build-scripts /tmp/securecall-secrets/ 2>/dev/null || true

# Создайте зашифрованный архив
cd /tmp
tar czf securecall-secrets.tar.gz securecall-secrets/
openssl enc -aes-256-cbc -salt -pbkdf2 -in securecall-secrets.tar.gz -out securecall-secrets.tar.gz.enc
rm securecall-secrets.tar.gz
```

### Импорт на MacBook

```bash
# Расшифруйте архив
openssl enc -aes-256-cbc -d -salt -pbkdf2 -in securecall-secrets.tar.gz.enc -out securecall-secrets.tar.gz
tar xzf securecall-secrets.tar.gz

# Скопируйте файлы в проект
cd securecall_flutter
cp /tmp/securecall-secrets/*.jks android/app/ 2>/dev/null || true
cp /tmp/securecall-secrets/*.keystore android/app/ 2>/dev/null || true
cp /tmp/securecall-secrets/key.properties android/ 2>/dev/null || true
cp /tmp/securecall-secrets/.env* . 2>/dev/null || true
cp /tmp/securecall-secrets/config.local.dart lib/core/constants/ 2>/dev/null || true
cp -r /tmp/securecall-secrets/build-scripts . 2>/dev/null || true
```

## Настройка на новом компьютере

### 1. Установите зависимости

```bash
flutter pub get
```

### 2. Настройте build скрипт (если нужен)

```bash
cp scripts/build-config.example.sh scripts/build-config.sh
# Отредактируйте scripts/build-config.sh с вашими секретами
chmod +x scripts/build-config.sh
```

### 3. Сборка приложения

#### Для разработки (localhost):
```bash
flutter run
```

#### Для продакшена (с секретами):
```bash
# Используйте build-config.sh или передайте переменные напрямую
flutter build apk \
  --dart-define=SERVER_HOST=thereisresume.mooo.com \
  --dart-define=SERVER_PORT=8443 \
  --dart-define=USE_HTTPS=true \
  --release
```

#### Для iOS:
```bash
flutter build ios \
  --dart-define=SERVER_HOST=thereisresume.mooo.com \
  --dart-define=SERVER_PORT=8443 \
  --dart-define=USE_HTTPS=true \
  --release
```

## Проверка безопасности

Убедитесь, что все секретные файлы в `.gitignore`:

```bash
# Проверьте, что файлы игнорируются
git status --ignored | grep -E "\.(jks|keystore|env|secret)"
```

## Важные замечания

1. **Никогда не коммитьте секреты в Git**
2. **Используйте сильные пароли для шифрования архивов**
3. **Удаляйте незашифрованные архивы после переноса**
4. **Храните пароли от архивов в безопасном месте (менеджер паролей)**
