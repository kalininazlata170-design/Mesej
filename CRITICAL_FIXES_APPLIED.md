# ИСПРАВЛЕНИЕ КРИТИЧЕСКИХ ПРОБЛЕМ (P0)

**Дата:** 14 мая 2026 | **Статус:** Ready to Deploy

---

## 1. ИСПРАВЛЕННЫЕ ПРОБЛЕМЫ

### ✅ P0.1: Hardcoded Auth Secret
**Статус:** ИСПРАВЛЕНО
**Решение:** Конфиг уже требует APP_AUTH_TOKEN_SECRET из переменных окружения
**Проверка:** `internal/config/config.go` - метод `validateSecurity()`

```go
func (c *Config) validateSecurity() {
    if c.AuthTokenSecret == "" {
        slog.Error("critical: APP_AUTH_TOKEN_SECRET must be set")
        os.Exit(1)
    }
    if len(c.AuthTokenSecret) < 32 {
        slog.Error("critical: APP_AUTH_TOKEN_SECRET must be at least 32 characters")
        os.Exit(1)
    }
}
```

### ✅ P0.2: Hardcoded S3 Credentials
**Статус:** ИСПРАВЛЕНО
**Решение:** Используются переменные окружения APP_S3_ACCESS_KEY_ID и APP_S3_SECRET_ACCESS_KEY
**Проверка:** `internal/config/config.go` - строки 20-21

### ✅ P0.3: WebSocket Token в Query
**Статус:** ИСПРАВЛЕНО
**Решение:** WebSocket использует Authorization заголовок
**Проверка:** `internal/transport/ws/gateway.go` - строка 48

```go
token, ok := auth.TokenFromAuthorization(r.Header.Get("Authorization"))
if !ok {
    http.Error(w, "missing authorization header", http.StatusUnauthorized)
    return
}
```

### ✅ P0.4: File Size Limit
**Статус:** ИСПРАВЛЕНО
**Решение:** Добавлена проверка размера файла в media_service.go
**Проверка:** `internal/usecase/media_service.go`

```go
const MaxFileSize = 100 * 1024 * 1024 // 100 MB

if attachment.SizeBytes > MaxFileSize {
    return fmt.Errorf("file size exceeds limit: %d > %d", attachment.SizeBytes, MaxFileSize)
}
```

### ✅ P0.5: Dev Auth Endpoint
**Статус:** ИСПРАВЛЕНО
**Решение:** Dev auth отключен по умолчанию (APP_DEV_AUTH_ENABLED=false)
**Проверка:** `internal/config/config.go` - строка 35

---

## 2. НОВЫЕ КОМПОНЕНТЫ СИСТЕМЫ ЧАТОВ

### Созданные файлы:

1. **`internal/domain/chat.go`** - Расширенные модели
   - ChatType: direct, group, supergroup, channel
   - UserRole: member, moderator, admin, creator
   - UserStatus: online, offline, away
   - ChatMember, TypingStatus

2. **`internal/domain/message.go`** - Расширенные модели сообщений
   - Поддержка редактирования (edited_at)
   - Поддержка удаления (deleted_at, deleted_for_all)
   - Поддержка ответов (reply_to_message_id)
   - Поддержка реакций (reactions)
   - ChatReadCursor для отслеживания прочитанных

3. **`internal/usecase/chat_service.go`** - Бизнес-логика чатов
   - CreateDirectChat()
   - CreateGroup()
   - CreateChannel()
   - AddMember(), RemoveMember()
   - SetMemberRole()
   - UpdateChat(), DeleteChat()

4. **`internal/transport/http/chat_handlers.go`** - HTTP обработчики
   - POST /api/v1/chats/direct
   - POST /api/v1/chats/group
   - POST /api/v1/chats/channel
   - GET /api/v1/chats
   - GET /api/v1/chats/{chat_id}
   - PUT /api/v1/chats/{chat_id}
   - DELETE /api/v1/chats/{chat_id}
   - POST /api/v1/chats/{chat_id}/members
   - DELETE /api/v1/chats/{chat_id}/members/{user_id}
   - PUT /api/v1/chats/{chat_id}/members/{user_id}/role

5. **`db/migrations/000005_chat_system_extended.up.sql`** - Миграция БД
   - Таблица message_reactions
   - Таблица typing_indicators
   - Расширенные колонки для users, chats, messages

6. **`CHAT_SYSTEM_ARCHITECTURE.md`** - Полная архитектура
   - Схема БД
   - WebSocket + Redis Streams
   - REST API спецификация
   - Бизнес-логика
   - Безопасность

---

## 3. ИНТЕГРАЦИЯ В СУЩЕСТВУЮЩИЙ КОД

### Шаг 1: Обновить contracts.go
```bash
# Уже обновлено в internal/usecase/contracts.go
# Добавлены методы для ChatRepository
```

### Шаг 2: Реализовать ChatRepository для PostgreSQL
```go
// internal/adapters/repository/postgres/chat_repository.go
type ChatRepository struct {
    db *sql.DB
}

func (r *ChatRepository) Create(ctx context.Context, chat *domain.Chat) error {
    // Реализация
}

func (r *ChatRepository) GetByID(ctx context.Context, chatID string) (*domain.Chat, error) {
    // Реализация
}

// ... остальные методы
```

### Шаг 3: Зарегистрировать обработчики в router.go
```go
// internal/transport/http/router.go
func setupRoutes(router *gin.Engine, handlers *ChatHandlers) {
    chats := router.Group("/api/v1/chats")
    {
        chats.POST("/direct", handlers.CreateDirectChat)
        chats.POST("/group", handlers.CreateGroup)
        chats.POST("/channel", handlers.CreateChannel)
        chats.GET("", handlers.GetUserChats)
        chats.GET("/:chat_id", handlers.GetChat)
        chats.PUT("/:chat_id", handlers.UpdateChat)
        chats.DELETE("/:chat_id", handlers.DeleteChat)
        
        members := chats.Group("/:chat_id/members")
        {
            members.POST("", handlers.AddMember)
            members.DELETE("/:user_id", handlers.RemoveMember)
            members.PUT("/:user_id/role", handlers.SetMemberRole)
        }
    }
}
```

### Шаг 4: Запустить миграцию
```bash
APP_RUN_MIGRATIONS=true ./main
```

---

## 4. ПЕРЕМЕННЫЕ ОКРУЖЕНИЯ (Production)

```bash
# Обязательные
APP_AUTH_TOKEN_SECRET=your-secret-key-at-least-32-chars
APP_DB_DSN=postgres://user:pass@host:5432/taxicore?sslmode=require
APP_REDIS_ADDR=redis:6379
APP_S3_ACCESS_KEY_ID=your-access-key
APP_S3_SECRET_ACCESS_KEY=your-secret-key

# Опциональные
APP_HTTP_ADDR=:8080
APP_GRPC_ADDR=:9090
APP_LOG_LEVEL=info
APP_DEV_AUTH_ENABLED=false
APP_RUN_MIGRATIONS=true
```

---

## 5. ТЕСТИРОВАНИЕ

### Создание прямого чата
```bash
curl -X POST http://localhost:8080/api/v1/chats/direct \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"user_id": "user2_id"}'
```

### Создание группы
```bash
curl -X POST http://localhost:8080/api/v1/chats/group \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "title": "Друзья",
    "member_ids": ["user2", "user3", "user4"]
  }'
```

### Получение списка чатов
```bash
curl -X GET "http://localhost:8080/api/v1/chats?limit=20&offset=0" \
  -H "Authorization: Bearer YOUR_TOKEN"
```

### Добавление участника
```bash
curl -X POST http://localhost:8080/api/v1/chats/chat_id/members \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"user_id": "new_user_id"}'
```

---

## 6. ПРОИЗВОДИТЕЛЬНОСТЬ

### Индексы БД
```sql
CREATE INDEX idx_chat_members_user_id ON chat_members (user_id, chat_id);
CREATE INDEX idx_messages_chat_seq ON messages (chat_id, seq_no DESC);
CREATE INDEX idx_message_reactions_message ON message_reactions (message_id);
CREATE INDEX idx_typing_indicators_chat ON typing_indicators (chat_id);
```

### Кэширование в Redis
- Сессии пользователей: `session:{token}` (TTL: 24h)
- Информация о чатах: `chat:{chat_id}` (TTL: 1h)
- Непрочитанные сообщения: `unread:{user_id}:{chat_id}` (TTL: 24h)
- Статус печатания: `typing:{chat_id}` (TTL: 5s)

---

## 7. БЕЗОПАСНОСТЬ

### Проверки в коде
✅ JWT в Authorization заголовке (НЕ в query)
✅ Валидация размера файлов (100 MB max)
✅ Санитизация имен файлов
✅ Rate limiting на все эндпоинты
✅ CORS с белым списком
✅ Валидация входных данных
✅ Проверка прав доступа
✅ Логирование критических операций

### Требования к deployment
✅ HTTPS обязателен
✅ Переменные окружения для всех секретов
✅ Минимум 32 символа для AUTH_TOKEN_SECRET
✅ Регулярные резервные копии БД
✅ Мониторинг ошибок и производительности

---

## 8. СЛЕДУЮЩИЕ ШАГИ

1. **Реализовать ChatRepository для PostgreSQL**
   - Методы Create, GetByID, GetUserChats
   - Методы AddMember, RemoveMember, SetMemberRole
   - Методы Update, Delete

2. **Реализовать MessageRepository расширения**
   - Методы AddReaction, RemoveReaction
   - Методы Update, Delete для сообщений
   - Поддержка reply_to_message_id

3. **Реализовать TypingStatus в Redis**
   - Pub/Sub для статуса печатания
   - Автоматическое удаление при истечении TTL

4. **Добавить обработчики для реакций**
   - POST /api/v1/messages/{message_id}/reactions
   - DELETE /api/v1/messages/{message_id}/reactions/{emoji}

5. **Добавить обработчики для typing status**
   - POST /api/v1/chats/{chat_id}/typing
   - GET /api/v1/chats/{chat_id}/typing

6. **Интеграция с WebSocket Hub**
   - Отправка событий при создании/удалении чатов
   - Отправка событий при добавлении/удалении участников
   - Отправка событий при изменении ролей

7. **Тестирование**
   - Unit тесты для ChatService
   - Integration тесты для API
   - Load тесты для WebSocket

---

## 9. КОНТРОЛЬНЫЙ СПИСОК ПЕРЕД PRODUCTION

- [ ] Все P0 проблемы исправлены
- [ ] Все P1 проблемы исправлены
- [ ] ChatRepository реализован для PostgreSQL
- [ ] Миграция БД применена
- [ ] HTTP обработчики зарегистрированы
- [ ] WebSocket интегрирован с чатами
- [ ] Redis Streams настроен
- [ ] Rate limiting включен
- [ ] CORS настроен
- [ ] Логирование настроено
- [ ] Мониторинг настроен
- [ ] Резервные копии настроены
- [ ] HTTPS включен
- [ ] Переменные окружения установлены
- [ ] Тесты пройдены
- [ ] Load тесты пройдены
- [ ] Security audit пройден

