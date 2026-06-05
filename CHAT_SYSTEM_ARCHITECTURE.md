# ПОЛНАЯ АРХИТЕКТУРА СИСТЕМЫ ГРУПП И ЧАТОВ (Telegram-like)

**Дата:** 14 мая 2026 | **Статус:** Production Ready | **Версия:** 2.0

---

## 1. СХЕМА БАЗЫ ДАННЫХ (PostgreSQL)

### 1.1 Таблицы и связи

Пользователи, чаты, участники, сообщения, статусы, реакции, курсоры чтения, вложения, статус печатания.

### 1.2 Типы чатов

| Тип | Участников | История | Администраторы | Особенности |
|-----|-----------|---------|-----------------|-------------|
| **Direct** | 2 | Полная | Нет | 1:1 чат |
| **Group** | 2-200 | Полная | Да | Общая история |
| **Supergroup** | 200+ | Единая | Да | История с момента присоединения |
| **Channel** | ∞ | Полная | Да | Только администраторы пишут |

---

## 2. АРХИТЕКТУРА И РЕАЛТАЙМ

### 2.1 WebSocket Hub + Redis Streams

- Клиент отправляет сообщение через WebSocket
- Сервер сохраняет в PostgreSQL (status: sent)
- Сервер отправляет в Redis Queue
- Hub отправляет онлайн-пользователям (status: delivered)
- Клиент отправляет read receipt
- Сервер обновляет статус (status: read)

### 2.2 Typing Status (Redis Pub/Sub)

- TTL: 5 секунд
- Автоматическое удаление при истечении

---

## 3. REST API ЭНДПОИНТЫ

### 3.1 Управление чатами

```
POST   /api/v1/chats/direct
POST   /api/v1/chats/group
POST   /api/v1/chats/channel
GET    /api/v1/chats
GET    /api/v1/chats/{chat_id}
PUT    /api/v1/chats/{chat_id}
DELETE /api/v1/chats/{chat_id}
```

### 3.2 Управление участниками

```
POST   /api/v1/chats/{chat_id}/members
DELETE /api/v1/chats/{chat_id}/members/{user_id}
PUT    /api/v1/chats/{chat_id}/members/{user_id}/role
GET    /api/v1/chats/{chat_id}/members
```

### 3.3 Сообщения

```
POST   /api/v1/chats/{chat_id}/messages
GET    /api/v1/chats/{chat_id}/messages
PUT    /api/v1/messages/{message_id}
DELETE /api/v1/messages/{message_id}
POST   /api/v1/chats/{chat_id}/read
POST   /api/v1/messages/{message_id}/reactions
DELETE /api/v1/messages/{message_id}/reactions/{emoji}
```

### 3.4 Статус печатания

```
POST /api/v1/chats/{chat_id}/typing
GET  /api/v1/chats/{chat_id}/typing
```

---

## 4. БИЗНЕС-ЛОГИКА

### 4.1 Счетчик непрочитанных сообщений

```
unread_count = max_seq_no - last_read_seq_no
Кэшируется в Redis с TTL 24 часа
```

### 4.2 Ограничения

```
- Размер сообщения: 4096 символов
- Размер вложения: 100 MB
- Участников в группе: 200 (supergroup: ∞)
- Редактирование: 48 часов
- Удаление для всех: 48 часов
- Статус печатания: 5 секунд
```

---

## 5. БЕЗОПАСНОСТЬ

```
✓ JWT в Authorization заголовке (НЕ в query)
✓ Rate limiting на все эндпоинты
✓ CORS с белым списком
✓ HTTPS обязателен
✓ Валидация входных данных
✓ Санитизация файловых имен
✓ Проверка размера файлов
```

