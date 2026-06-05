# ПОЛНОЕ РУКОВОДСТВО: Авторизация и Регистрация

**Дата:** 14 мая 2026 | **Статус:** Операционные эндпоинты

---

## ПРОБЛЕМА

Не отвечают эндпоинты авторизации.

### Причины:

1. **Неправильные эндпоинты** - вы используете `/api/v1/auth/register`, а сервер ожидает `/v1/auth/otp/start`
2. **Короткий AUTH_TOKEN_SECRET** - требуется минимум 32 символа
3. **Не запущен сервис** - сервис `app` не работает

---

## РЕШЕНИЕ

### Шаг 1: Остановить текущие сервисы

```bash
docker-compose down
```

### Шаг 2: Обновить docker-compose.yml

Обновленные параметры:
- `APP_AUTH_TOKEN_SECRET` - теперь 64 символа (больше 32)
- `APP_S3_ACCESS_KEY_ID` и `APP_S3_SECRET_ACCESS_KEY` - добавлены

### Шаг 3: Запустить сервисы

```bash
docker-compose up -d
```

### Шаг 4: Проверить статус

```bash
docker-compose ps

# Ожидаемые сервисы:
# - app (8080)
# - postgres (5432)
# - redis (6379)
# - prometheus (9091)
```

### Шаг 5: Проверить логи

```bash
docker-compose logs app --tail 50
```

---

## ПРАВИЛЬНЫЕ ЭНДПОИНТЫ

### ПОРТ: 18080 (не 8080!)

```bash
# Проверка статуса
curl http://localhost:18080/healthz

# Ответ:
# {"status":"ok"}
```

### 1. НАЧАТЬ АВТОРИЗАЦИЮ (OTP)

```bash
curl -X POST http://localhost:18080/v1/auth/otp/start \
  -H "Content-Type: application/json" \
  -d '{
    "login": "+79991234567",
    "display_name": "Test User"
  }'

# Ответ:
# {
#   "challenge_id": "chal_123...",
#   "expires_at": "2026-05-14T23:45:00Z"
# }
```

### 2. ПОДТВЕРДИТЬ КОД

```bash
# Код всегда "000000" в dev режиме
curl -X POST http://localhost:18080/v1/auth/otp/verify \
  -H "Content-Type: application/json" \
  -d '{
    "challenge_id": "chal_123...",
    "code": "000000",
    "device_id": "device_1",
    "platform": "web",
    "push_token": ""
  }'

# Ответ:
# {
#   "access_token": "eyJ...",
#   "refresh_token": "ref_...",
#   "user_id": "user_123..."
# }
```

### 3. ОБНОВИТЬ ТОКЕН

```bash
curl -X POST http://localhost:18080/v1/auth/refresh \
  -H "Content-Type: application/json" \
  -d '{
    "refresh_token": "ref_...",
    "device_id": "device_1"
  }'

# Ответ:
# {
#   "access_token": "eyJ...",
#   "refresh_token": "ref_..."
# }
```

### 4. ВЫЙТИ ИЗ СИСТЕМЫ

```bash
curl -X POST http://localhost:18080/v1/auth/logout \
  -H "Authorization: Bearer eyJ..." \
  -H "Content-Type: application/json" \
  -d '{}'

# Ответ:
# {"status":"ok"}
```

---

## ПОЛНЫЙ ПОТОК ТЕСТИРОВАНИЯ

### 1. Получите токен

```bash
# Начните авторизацию
RESP=$(curl -s -X POST http://localhost:18080/v1/auth/otp/start \
  -H "Content-Type: application/json" \
  -d '{
    "login": "+79991234567",
    "display_name": "Test User"
  }')

echo $RESP

# Найдите challenge_id и сохраните его
CHALLENGE_ID=$(echo $RESP | grep -o '"challenge_id":"[^"]*' | cut -d'"' -f4)
echo "Challenge ID: $CHALLENGE_ID"
```

### 2. Подтвердите код

```bash
TOKENS=$(curl -s -X POST http://localhost:18080/v1/auth/otp/verify \
  -H "Content-Type: application/json" \
  -d "{
    \"challenge_id\": \"$CHALLENGE_ID\",
    \"code\": \"000000\",
    \"device_id\": \"device_1\",
    \"platform\": \"web\",
    \"push_token\": \"\"
  }")

echo $TOKENS

# Найдите access_token
ACCESS_TOKEN=$(echo $TOKENS | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)
echo "Access Token: $ACCESS_TOKEN"
```

### 3. Получите список чатов

```bash
curl -X GET http://localhost:18080/v1/chats \
  -H "Authorization: Bearer $ACCESS_TOKEN"

# Ответ:
# []
```

### 4. Создайте чат

```bash
curl -X POST http://localhost:18080/v1/chats \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "type": "direct",
    "member_ids": ["user_2"]
  }'
```

---

## ОШИБКи И Отладка

### Ошибка: "connection refused"

```bash
# Проверьте, что сервис запущен
docker-compose ps

# Проверьте логи
docker-compose logs app
```

### Ошибка: "invalid token secret"

```bash
# Проверьте, что APP_AUTH_TOKEN_SECRET имеет минимум 32 символа
echo -n "dev-local-auth-secret-change-me-at-least-32-chars-long-for-security" | wc -c
# Ответ: 64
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

## ПОЛЕЗНЫЕ КОМАНды

### Проверить статус сервисов

```bash
docker-compose ps
```

### Посмотреть логи

```bash
docker-compose logs app -f
```

### Остановить сервисы

```bash
docker-compose down
```

### Очистить данные

```bash
docker-compose down -v
```

### Перестроить имаж

```bash
docker-compose build --no-cache
docker-compose up -d
```

---

## ПОРТЫ

| Сервис | Порт | URL |
|---------|------|-----|
| API | 18080 | http://localhost:18080 |
| gRPC | 9090 | localhost:9090 |
| PostgreSQL | 5432 | localhost:5432 |
| Redis | 6379 | localhost:6379 |
| Prometheus | 9091 | http://localhost:9091 |

---

## ПОследние шаги

1. Проверьте статус сервиса: `curl http://localhost:18080/healthz`
2. Начните авторизацию: `POST /v1/auth/otp/start`
3. Подтвердите код: `POST /v1/auth/otp/verify`
4. Получите токен и тестируйте API

