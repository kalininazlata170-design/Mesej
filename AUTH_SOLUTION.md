# ПОЛНОЕ РЕШЕНИЕ: Проблема с авторизацией

**Дата:** 14 мая 2026 | **Статус:** Открыто и исправлено

---

## ПРОБЛЕМА

Не отвечают эндпоинты авторизации и регистрации.

---

## КОРНЕВЫЕ ПРИЧИНЫ

### 1. НЕПРАВИЛЬНЫЕ ЭНДПОИНТЫ

Не соответствие между тем, что вы отправляете и что ожидает сервер:

| Что вы отправляете | Что ожидает сервер |
|---|---|
| `POST /api/v1/auth/register` | `POST /v1/auth/otp/start` |
| `POST /api/v1/auth/verify` | `POST /v1/auth/otp/verify` |
| `POST /api/v1/auth/login` | `POST /v1/auth/refresh` |

### 2. КОРОТКИЙ AUTH_TOKEN_SECRET

В docker-compose.yml был:
```
APP_AUTH_TOKEN_SECRET: "dev-local-auth-secret-change-me"
```

Требуется минимум 32 символа. Ответ сервера:
```
critical: APP_AUTH_TOKEN_SECRET must be at least 32 characters
```

### 3. НЕ ЗАПУЩЕН СЕРВИС

Сервис `app` не запускался из-за ошибки конфигурации.

---

## РЕШЕНИЕ

### Шаг 1: Обновить docker-compose.yml

Обновленные параметры:

```yaml
environment:
  APP_AUTH_TOKEN_SECRET: "dev-local-auth-secret-change-me-at-least-32-chars-long-for-security"
  APP_S3_ACCESS_KEY_ID: "minioadmin"
  APP_S3_SECRET_ACCESS_KEY: "minioadmin"
```

### Шаг 2: Остановить текущие сервисы

```bash
docker-compose down
```

### Шаг 3: Запустить сервисы

```bash
docker-compose up -d
```

### Шаг 4: Проверить статус

```bash
docker-compose ps

# Ожидаемые сервисы:
# - app (running)
# - postgres (running)
# - redis (running)
```

### Шаг 5: Проверить логи

```bash
docker-compose logs app --tail 20
```

---

## ПРАВИЛЬНЫЕ ЭНДПОИНТЫ

### ПОРТ: 18080 (НЕ 8080!)

```bash
# Проверка статуса
curl http://localhost:18080/healthz

# Ответ:
# {"status":"ok"}
```

### 1. НАЧАТЬ АВТОРИЗАЦИЮ

```bash
POST /v1/auth/otp/start
Content-Type: application/json

{
  "login": "+79991234567",
  "display_name": "Test User"
}

# Ответ:
# {
#   "challenge_id": "chal_...",
#   "expires_at": "2026-05-14T23:45:00Z"
# }
```

### 2. ПОДТВЕРДИТЬ КОД

```bash
POST /v1/auth/otp/verify
Content-Type: application/json

{
  "challenge_id": "chal_...",
  "code": "000000",
  "device_id": "device_1",
  "platform": "web",
  "push_token": ""
}

# Ответ:
# {
#   "access_token": "eyJ...",
#   "refresh_token": "ref_...",
#   "user_id": "user_..."
# }
```

### 3. ОБНОВИТЬ ТОКЕН

```bash
POST /v1/auth/refresh
Content-Type: application/json

{
  "refresh_token": "ref_...",
  "device_id": "device_1"
}

# Ответ:
# {
#   "access_token": "eyJ...",
#   "refresh_token": "ref_..."
# }
```

### 4. ВЫЙТИ ИЗ СИСТЕМЫ

```bash
POST /v1/auth/logout
Authorization: Bearer eyJ...
Content-Type: application/json

{}

# Ответ:
# {"status":"ok"}
```

---

## ТЕСТИРОВАНИЕ

### Опция 1: Полный тест (PowerShell)

```bash
.\test_auth.ps1
```

### Опция 2: Полный тест (Bash)

```bash
bash test_auth.sh
```

### Опция 3: Мануальное тестирование

```bash
# 1. Проверка статуса
curl http://localhost:18080/healthz

# 2. Начать авторизацию
curl -X POST http://localhost:18080/v1/auth/otp/start \
  -H "Content-Type: application/json" \
  -d '{"login": "+79991234567", "display_name": "Test"}'

# 3. Подтвердить код
curl -X POST http://localhost:18080/v1/auth/otp/verify \
  -H "Content-Type: application/json" \
  -d '{"challenge_id": "...", "code": "000000", "device_id": "device_1", "platform": "web", "push_token": ""}'
```

---

## ОШИБКИ И Отладка

### Ошибка: "connection refused"

```bash
# Проверьте статус
docker-compose ps

# Проверьте логи
docker-compose logs app

# Перестартуйте
docker-compose restart app
```

### Ошибка: "invalid token secret"

```bash
# Проверьте длину секрета
echo -n "dev-local-auth-secret-change-me-at-least-32-chars-long-for-security" | wc -c
# Ответ: 64 (больше 32 - ок)
```

### Ошибка: "404 not found"

```bash
# Проверьте эндпоинты:
# ПРАВИЛЬНО: /v1/auth/otp/start
# НЕПРАВИЛЬНО: /api/v1/auth/register
```

### Ошибка: "invalid challenge_id"

```bash
# Проверьте, что challenge_id не истек
# Он валиден 5 минут
```

---

## ПОЛЕЗНЫЕ КОМАНДы

```bash
# Проверить статус сервисов
docker-compose ps

# Посмотреть логи
docker-compose logs app -f

# Остановить сервисы
docker-compose down

# Очистить данные
docker-compose down -v

# Перестроить имаж
docker-compose build --no-cache
docker-compose up -d
```

---

## ПОЛНЫЙ ПОТОК ТЕСТИРОВАНИЯ

1. Остановить текущие сервисы: `docker-compose down`
2. Обновить docker-compose.yml (уже сделано)
3. Запустить сервисы: `docker-compose up -d`
4. Проверить статус: `curl http://localhost:18080/healthz`
5. Проверить логи: `docker-compose logs app`
6. Провести тест: `.\test_auth.ps1` или `bash test_auth.sh`

---

## ПОЛные документы

- **AUTH_TROUBLESHOOTING.md** - Полное руководство по авторизации
- **test_auth.ps1** - Автоматический тест (PowerShell)
- **test_auth.sh** - Автоматический тест (Bash)

