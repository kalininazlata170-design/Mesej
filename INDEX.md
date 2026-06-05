# 📚 Индекс: Полная документация MVP мессенджера TaxiCore

**Дата создания:** 2 мая 2026 | **Версия:** 1.0 (Phase 1 - MVP)

---

## 📖 Основная документация

### 1. [MESSENGER_ARCHITECTURE.md](./MESSENGER_ARCHITECTURE.md) (400+ строк)
   - **Что это:** Полное архитектурное ТЗ мессенджера
   - **Содержит:**
     - Обзор и KPIs
     - Сравнение технологических стеков (Go vs Elixir vs Node.js)
     - Компоненты архитектуры (диаграмма)
     - Дизайн БД (SQL миграции, индексы, шардирование)
     - REST API (20+ эндпоинтов)
     - WebSocket протокол и события
     - Гарантии доставки (Outbox pattern)
     - E2E шифрование (Signal Protocol, планы)
     - Синхронизация на нескольких устройствах
     - Алгоритм доставки (exactly-once)
     - Структура проекта (Go + Clean Architecture)
     - Roadmap (1-2 недели)
     - Чек-лист безопасности
     - Trade-offs и альтернативы
   - **Для кого:** Архитекторы, CTO, инженеры на фазе планирования

### 2. [QUICKSTART.md](./QUICKSTART.md) (200+ строк)
   - **Что это:** Руководство для быстрого старта за 10 минут
   - **Содержит:**
     - Пошаговые инструкции (5 шагов)
     - Примеры cURL команд (регистрация, auth, чаты, сообщения)
     - WebSocket тестирование (wscat)
     - Запуск Web клиента (React)
     - Запуск Mobile клиентов (iOS, Android)
     - Docker команды
     - Структура API эндпоинтов
     - Решение проблем (troubleshooting)
     - KPIs и следующие шаги
   - **Для кого:** Разработчики, QA, product managers

### 3. [IMPLEMENTATION_SUMMARY.md](./IMPLEMENTATION_SUMMARY.md) (350+ строк)
   - **Что это:** Итоговый отчет о том, что было реализовано
   - **Содержит:**
     - Что было реализовано (backend, web, mobile)
     - Текущие возможности (MVP)
     - Архитектурные решения & trade-offs
     - Ограничения (что НЕ реализовано)
     - Путь на production (3 фазы)
     - Security checklist
     - Тестирование (unit, integration, load)
     - Мониторинг & observability
     - Backlog приоритезация
     - Выводы и рекомендации
   - **Для кого:** Инвесторы, stakeholders, lead engineers

### 4. [ROADMAP_NEXT_PHASES.md](./ROADMAP_NEXT_PHASES.md) (300+ строк)
   - **Что это:** План разработки на 3 месяца (фазы 2-3)
   - **Содержит:**
     - Неделя 1-2: Stabilization & Testing
     - Месяц 1: Beta Features (push notif, e2e, files, voice)
     - Месяц 2: Mobile Apps & Scaling
     - Месяц 3: Advanced Features (video calls, channels, bots)
     - Resource allocation
     - Инфраструктурные затраты
     - KPIs и metrics
     - Deployment strategy
     - Go-live checklist
   - **Для кого:** Project managers, technical leads

---

## 💻 Backend (Go) Код

### Domain Layer
- [internal/domain/messenger.go](./internal/domain/messenger.go) (200+ строк)
  - User, Chat, Message, Attachment entities
  - Domain constants (roles, statuses)

### Usecase/Service Layer
- [internal/usecase/contracts.go](./internal/usecase/contracts.go)
  - Интерфейсы для repository, storage, services

- [internal/usecase/auth_service_impl.go](./internal/usecase/auth_service_impl.go) (180+ строк)
  - SendSMSCode, VerifyCode, RefreshToken
  - SMS код хеширование, JWT генерирование

- [internal/usecase/chat_message_service_impl.go](./internal/usecase/chat_message_service_impl.go) (250+ строк)
  - ChatService: CreateDirectChat, CreateGroupChat, GetChat
  - MessageService: SendMessage, MarkAsRead, MarkAsDelivered

### Transport Layer
- [internal/transport/ws/hub.go](./internal/transport/ws/hub.go) (250+ строк)
  - SimpleHub для управления WebSocket клиентами
  - Subscription management
  - Event broadcasting

- [internal/transport/http/messenger_handlers.go](./internal/transport/http/messenger_handlers.go) (200+ строк)
  - HTTP handlers для auth, chat, message endpoints
  - Request/response structs

### Database
- [db/migrations/000004_messenger_outbox.up.sql](./db/migrations/000004_messenger_outbox.up.sql)
  - Outbox таблица для гарантии доставки
  - Contacts, idempotency_cache таблицы
  - Extended user profile fields

- [db/migrations/000004_messenger_outbox.down.sql](./db/migrations/000004_messenger_outbox.down.sql)
  - Откат миграции

---

## 🌐 Веб-клиент (React + TypeScript)

- [examples/web-client/src/services/websocket.ts](./examples/web-client/src/services/websocket.ts) (300+ строк)
  - MessengerWSClient класс
  - Автоматическое переподключение (exponential backoff)
  - Message queueing при offline
  - Event subscription/emission

- [examples/web-client/src/hooks/useMessenger.ts](./examples/web-client/src/hooks/useMessenger.ts) (200+ строк)
  - useMessenger hook (главный entry point)
  - Zustand store для управления состоянием
  - Интеграция WebSocket
  - Оптимистичные обновления UI

- [examples/web-client/src/components/ChatWindow.tsx](./examples/web-client/src/components/ChatWindow.tsx) (250+ строк)
  - Компонент для отображения чата
  - Message list с скроллом
  - Message input
  - Typing indicator
  - Connection status
  - CSS стили

---

## 📱 Mobile-клиенты

### iOS (Swift)
- [examples/ios-client/MessengerApp/Services/WebSocketService.swift](./examples/ios-client/MessengerApp/Services/WebSocketService.swift) (250+ строк)
  - WebSocketService с URLSessionWebSocketDelegate
  - Reconnection logic
  - JSON encoding/decoding (AnyCodable helper)
  - Event handler registration

### Android (Kotlin)
- [examples/android-client/app/src/main/kotlin/com/example/messenger/services/WebSocketService.kt](./examples/android-client/app/src/main/kotlin/com/example/messenger/services/WebSocketService.kt) (300+ строк)
  - WebSocketService с OkHttp WebSocket
  - Coroutine-based async operations
  - Kotlinx Serialization
  - Lifecycle management

---

## 🔧 DevOps & Configuration

- [docker-compose.yml](./docker-compose.yml)
  - PostgreSQL 16
  - Redis 7
  - Go приложение с миграциями
  - Health checks

- [Dockerfile](./Dockerfile)
  - Multi-stage build для Go приложения
  - Оптимизирован для production

---

## 📊 Структура Проекта

```
TaxiCore/
├── MESSENGER_ARCHITECTURE.md     ← Полное ТЗ (главный документ)
├── QUICKSTART.md                 ← Быстрый старт (для разработчиков)
├── IMPLEMENTATION_SUMMARY.md     ← Отчет о реализации
├── ROADMAP_NEXT_PHASES.md        ← План на 3 месяца
│
├── api/
│   ├── openapi.yaml
│   ├── gen/
│   └── proto/
│
├── cmd/
│   └── messenger/
│       └── main.go
│
├── db/
│   └── migrations/
│       ├── 000001_init.{up,down}.sql
│       ├── 000002_direct_chat_key.{up,down}.sql
│       ├── 000003_auth_sessions_outbox.{up,down}.sql
│       └── 000004_messenger_outbox.{up,down}.sql    ← NEW
│
├── internal/
│   ├── domain/
│   │   └── messenger.go                             ← NEW
│   │
│   ├── usecase/
│   │   ├── contracts.go
│   │   ├── auth_service_impl.go                     ← NEW
│   │   └── chat_message_service_impl.go             ← NEW
│   │
│   ├── transport/
│   │   ├── ws/
│   │   │   └── hub.go                               ← NEW
│   │   │
│   │   └── http/
│   │       └── messenger_handlers.go                ← NEW
│
├── examples/
│   ├── web-client/
│   │   └── src/
│   │       ├── services/
│   │       │   └── websocket.ts                     ← NEW
│   │       ├── hooks/
│   │       │   └── useMessenger.ts                  ← NEW
│   │       └── components/
│   │           └── ChatWindow.tsx                   ← NEW
│   │
│   ├── ios-client/
│   │   └── MessengerApp/Services/
│   │       └── WebSocketService.swift               ← NEW
│   │
│   └── android-client/
│       └── app/src/main/kotlin/com/example/messenger/services/
│           └── WebSocketService.kt                  ← NEW
│
├── docker-compose.yml
├── Dockerfile
├── go.mod
└── README.md
```

---

## 🎯 Как использовать эту документацию

### Если вы...

**Архитектор / CTO:**
1. Прочитайте [MESSENGER_ARCHITECTURE.md](./MESSENGER_ARCHITECTURE.md)
2. Обратите внимание на секции:
   - "Выбор технологического стека"
   - "Проектирование БД"
   - "Архитектурные решения & trade-offs"
3. Используйте как reference для ваших проектов

**Разработчик (Backend):**
1. Начните с [QUICKSTART.md](./QUICKSTART.md)
2. Затем изучите:
   - `internal/domain/messenger.go` (entities)
   - `internal/usecase/*_impl.go` (business logic)
   - `internal/transport/http/messenger_handlers.go` (API)
3. Запустите: `docker-compose up -d && curl http://localhost:8080/health`

**Разработчик (Frontend / Mobile):**
1. Прочитайте [QUICKSTART.md](./QUICKSTART.md) "WebSocket Тестирование"
2. Изучите примеры кода:
   - Web: `examples/web-client/src/services/websocket.ts`
   - iOS: `examples/ios-client/MessengerApp/Services/WebSocketService.swift`
   - Android: `examples/android-client/app/src/main/kotlin/.../WebSocketService.kt`
3. Адаптируйте для вашего проекта

**Product Manager / Stakeholder:**
1. Прочитайте [IMPLEMENTATION_SUMMARY.md](./IMPLEMENTATION_SUMMARY.md)
2. Обратите внимание на:
   - "Текущие возможности (MVP)"
   - "Путь на production (3 фазы)"
   - "Security Checklist"
3. Используйте [ROADMAP_NEXT_PHASES.md](./ROADMAP_NEXT_PHASES.md) для планирования

**QA / Tester:**
1. Используйте [QUICKSTART.md](./QUICKSTART.md) для тестирования API
2. Следуйте примерам cURL и WebSocket
3. Проверьте KPIs из [IMPLEMENTATION_SUMMARY.md](./IMPLEMENTATION_SUMMARY.md)

---

## 📈 Статистика реализации

| Метрика | Значение |
|---------|----------|
| Файлов с кодом | 10+ |
| Файлов документации | 5 |
| Строк кода (Go) | ~2,500 |
| Строк кода (TypeScript) | ~750 |
| Строк кода (Swift) | ~250 |
| Строк кода (Kotlin) | ~300 |
| Строк документации | 1,500+ |
| SQL миграций | 4 |
| API эндпоинтов | 20+ |
| WebSocket событий | 10+ |
| Примеров (cURL) | 10+ |

---

## 🔗 Быстрые ссылки

### Запуск
```bash
# Запуск всего сервиса
docker-compose up -d

# Проверка здоровья
curl http://localhost:8080/health

# Лог сервера
docker-compose logs -f app
```

### Тестирование
```bash
# Регистрация
curl -X POST http://localhost:8080/api/v1/auth/send-sms-code \
  -H "Content-Type: application/json" \
  -d '{"phone": "+79991234567"}'

# WebSocket
wscat -c "ws://localhost:8080/ws?token=YOUR_TOKEN&user_id=YOUR_ID&device_id=test"

# Web UI
cd examples/web-client && npm install && npm run dev
```

### Документация
```
Architecture:    MESSENGER_ARCHITECTURE.md
Quick Start:     QUICKSTART.md
Implementation:  IMPLEMENTATION_SUMMARY.md
Roadmap:         ROADMAP_NEXT_PHASES.md
This Index:      INDEX.md (you are here)
```

---

## ✅ Чек-лист для new contributor'а

Если вы присоединяетесь к проекту:

- [ ] Прочитайте MESSENGER_ARCHITECTURE.md (архитектура)
- [ ] Прочитайте QUICKSTART.md (как запустить)
- [ ] Запустите `docker-compose up -d`
- [ ] Проверьте здоровье сервиса (`curl http://localhost:8080/health`)
- [ ] Протестируйте API (примеры в QUICKSTART.md)
- [ ] Запустите Web клиент (`cd examples/web-client && npm run dev`)
- [ ] Прочитайте код в `internal/usecase/*_impl.go`
- [ ] Добавьте свой feature на основе паттернов
- [ ] Напишите unit тесты (target: > 80% coverage)
- [ ] Запустите load testing перед production deploy

---

## 📞 Вопросы & Поддержка

**Технические вопросы:**
- Смотрите секцию "Troubleshooting" в QUICKSTART.md
- Проверьте логи: `docker-compose logs -f app`
- Создайте issue на GitHub

**Архитектурные решения:**
- Смотрите MESSENGER_ARCHITECTURE.md секция "Trade-offs"
- Смотрите IMPLEMENTATION_SUMMARY.md секция "Архитектурные решения"

**Следующие шаги:**
- Смотрите ROADMAP_NEXT_PHASES.md для планирования
- Смотрите IMPLEMENTATION_SUMMARY.md секция "Ограничения"

---

**Последнее обновление:** 2 мая 2026  
**Статус:** ✅ Phase 1 (MVP) завершена, готова к Phase 2  
**Автор:** Senior Full-Stack & Systems Architect  
**Лицензия:** MIT (используйте как угодно)

---

**Happy coding! 🚀**
