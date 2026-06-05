# 📱 TaxiCore Android Client - Руководство Тестирования

**Статус:** ✅ Backend готов к Android клиентам (после исправлений P0)

---

## 📋 Требования

### Для разработки
- Android Studio 2024.1+ (Electric Eel)
- Kotlin 1.9+
- Target API 34+ (Android 14+)
- Min API 24 (Android 7.0+)

### Зависимости
```gradle
dependencies {
    // HTTP Client
    implementation 'com.squareup.okhttp3:okhttp:4.11.0'
    implementation 'com.squareup.okhttp3:logging-interceptor:4.11.0'
    
    // JSON
    implementation 'com.google.code.gson:gson:2.10.1'
    
    // WebSocket
    implementation 'com.neovisionaries:nv-websocket-client:2.14'
    
    // Coroutines
    implementation 'org.jetbrains.kotlinx:kotlinx-coroutines-core:1.7.3'
    implementation 'org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3'
    
    // Networking
    implementation 'androidx.lifecycle:lifecycle-runtime-ktx:2.6.2'
    
    // Testing
    testImplementation 'junit:junit:4.13.2'
    testImplementation 'org.mockito.kotlin:mockito-kotlin:5.1.0'
}
```

---

## 🏗️ Архитектура Android Приложения

```
app/src/
├── main/
│   ├── kotlin/
│   │   └── com/taxicore/
│   │       ├── ui/
│   │       │   ├── chat/
│   │       │   │   ├── ChatListScreen.kt
│   │       │   │   ├── ChatDetailScreen.kt
│   │       │   │   └── MessageAdapter.kt
│   │       │   ├── auth/
│   │       │   │   └── LoginActivity.kt
│   │       │   └── common/
│   │       │       └── BaseActivity.kt
│   │       ├── service/
│   │       │   ├── MessengerService.kt
│   │       │   ├── WebSocketManager.kt
│   │       │   ├── AuthManager.kt
│   │       │   └── StorageManager.kt
│   │       ├── model/
│   │       │   ├── Chat.kt
│   │       │   ├── Message.kt
│   │       │   ├── User.kt
│   │       │   └── Attachment.kt
│   │       ├── database/
│   │       │   ├── ChatDao.kt
│   │       │   ├── MessageDao.kt
│   │       │   └── AppDatabase.kt
│   │       ├── repository/
│   │       │   ├── ChatRepository.kt
│   │       │   ├── MessageRepository.kt
│   │       │   └── AuthRepository.kt
│   │       └── Application.kt
│   ├── res/
│   │   ├── layout/
│   │   │   ├── activity_login.xml
│   │   │   ├── activity_chat_list.xml
│   │   │   ├── activity_chat_detail.xml
│   │   │   └── item_message.xml
│   │   └── values/
│   │       ├── strings.xml
│   │       ├── colors.xml
│   │       └── dimens.xml
│   └── AndroidManifest.xml
└── test/
    └── kotlin/...
```

---

## 🔧 Реализация Key Components

### 1️⃣ AuthManager - Управление Аутентификацией

```kotlin
// service/AuthManager.kt
class AuthManager(private val context: Context) {
    private val prefs = context.getSharedPreferences("auth", Context.MODE_PRIVATE)
    private val apiClient = ApiClient()
    
    data class TokenInfo(
        val accessToken: String,
        val refreshToken: String,
        val expiresIn: Long,
        val userId: String
    )
    
    suspend fun requestOTP(phone: String): String {
        // Step 1: Send phone
        val response = apiClient.post(
            "/v1/auth/send-sms-code",
            mapOf("phone" to phone)
        )
        return response.getOrNull()?.get("challenge_id") as? String ?: ""
    }
    
    suspend fun verifyCode(
        phone: String,
        code: String,
        deviceName: String
    ): Result<TokenInfo> = runCatching {
        val response = apiClient.post(
            "/v1/auth/verify-code",
            mapOf(
                "phone" to phone,
                "code" to code,
                "device_name" to deviceName,
                "device_platform" to "android"
            )
        )
        
        val json = response.getOrThrow()
        val tokenInfo = TokenInfo(
            accessToken = json.getString("access_token"),
            refreshToken = json.getString("refresh_token"),
            expiresIn = json.getLong("expires_in"),
            userId = json.getString("user_id")
        )
        
        // Save tokens locally
        saveTokenInfo(tokenInfo)
        return Result.success(tokenInfo)
    }
    
    suspend fun refreshToken(): Result<TokenInfo> = runCatching {
        val currentRefresh = prefs.getString("refresh_token", null)
            ?: throw IllegalStateException("No refresh token")
        
        val response = apiClient.post(
            "/v1/auth/refresh",
            mapOf("refresh_token" to currentRefresh)
        )
        
        val tokenInfo = TokenInfo(
            accessToken = response.getString("access_token"),
            refreshToken = response.getString("refresh_token"),
            expiresIn = response.getLong("expires_in"),
            userId = response.getString("user_id")
        )
        
        saveTokenInfo(tokenInfo)
        return Result.success(tokenInfo)
    }
    
    fun getAccessToken(): String? = prefs.getString("access_token", null)
    
    fun getUserId(): String? = prefs.getString("user_id", null)
    
    fun isLoggedIn(): Boolean = getAccessToken() != null
    
    private fun saveTokenInfo(info: TokenInfo) {
        prefs.edit().apply {
            putString("access_token", info.accessToken)
            putString("refresh_token", info.refreshToken)
            putLong("expires_in", info.expiresIn)
            putString("user_id", info.userId)
            apply()
        }
    }
    
    fun logout() {
        prefs.edit().clear().apply()
    }
}
```

### 2️⃣ WebSocketManager - Real-time Сообщения

```kotlin
// service/WebSocketManager.kt
class WebSocketManager(
    private val baseUrl: String,
    private val authManager: AuthManager,
    private val chatRepository: ChatRepository
) {
    private var webSocket: WebSocket? = null
    private var isConnecting = false
    private var reconnectAttempts = 0
    private val maxReconnectAttempts = 10
    private val backoffMultiplier = 2L
    private val initialBackoffMs = 1000L
    
    private val listeners = mutableListOf<WebSocketListener>()
    
    interface WebSocketListener {
        fun onConnected()
        fun onDisconnected(reason: String)
        fun onError(error: Throwable)
        fun onMessageReceived(message: WebSocketEvent)
    }
    
    sealed class WebSocketEvent {
        data class MessageSent(
            val chatId: String,
            val messageId: String,
            val seqNo: Int
        ) : WebSocketEvent()
        
        data class MessageDelivered(
            val chatId: String,
            val messageId: String,
            val deliveredAt: Long
        ) : WebSocketEvent()
        
        data class MessageRead(
            val chatId: String,
            val messageId: String,
            val readBy: String,
            val readAt: Long
        ) : WebSocketEvent()
        
        data class TypingIndicator(
            val chatId: String,
            val userId: String,
            val isTyping: Boolean
        ) : WebSocketEvent()
        
        data class UserOnlineStatus(
            val userId: String,
            val isOnline: Boolean,
            val lastSeen: Long?
        ) : WebSocketEvent()
    }
    
    fun addListener(listener: WebSocketListener) {
        listeners.add(listener)
    }
    
    fun removeListener(listener: WebSocketListener) {
        listeners.remove(listener)
    }
    
    fun connect() {
        if (isConnecting || webSocket != null) return
        
        isConnecting = true
        reconnectAttempts = 0
        
        try {
            val token = authManager.getAccessToken()
                ?: throw IllegalStateException("No auth token available")
            
            val deviceId = android.os.Build.SERIAL
            val wsUrl = baseUrl.replace("http://", "ws://")
                .replace("https://", "wss://")
            
            // Using Authorization header for WebSocket
            val client = OkHttpClient.Builder()
                .readTimeout(0, TimeUnit.MILLISECONDS)
                .addInterceptor { chain ->
                    chain.proceed(
                        chain.request().newBuilder()
                            .addHeader("Authorization", "Bearer $token")
                            .build()
                    )
                }
                .build()
            
            val request = Request.Builder()
                .url("$wsUrl/ws?device_id=$deviceId")
                .build()
            
            webSocket = client.newWebSocket(request, object : WebSocketListener() {
                override fun onOpen(webSocket: WebSocket, response: Response) {
                    super.onOpen(webSocket, response)
                    isConnecting = false
                    reconnectAttempts = 0
                    Log.d(TAG, "WebSocket connected")
                    listeners.forEach { it.onConnected() }
                    
                    // Start ping to keep connection alive
                    startPingPong()
                }
                
                override fun onMessage(webSocket: WebSocket, text: String) {
                    super.onMessage(webSocket, text)
                    try {
                        val event = parseWebSocketEvent(text)
                        listeners.forEach { it.onMessageReceived(event) }
                    } catch (e: Exception) {
                        Log.e(TAG, "Error parsing WS message", e)
                    }
                }
                
                override fun onFailure(
                    webSocket: WebSocket,
                    t: Throwable,
                    response: Response?
                ) {
                    super.onFailure(webSocket, t, response)
                    Log.e(TAG, "WebSocket error", t)
                    listeners.forEach { it.onError(t) }
                    this@WebSocketManager.webSocket = null
                    isConnecting = false
                    scheduleReconnect()
                }
                
                override fun onClosed(
                    webSocket: WebSocket,
                    code: Int,
                    reason: String
                ) {
                    super.onClosed(webSocket, code, reason)
                    Log.d(TAG, "WebSocket closed: $code $reason")
                    listeners.forEach { it.onDisconnected(reason) }
                    this@WebSocketManager.webSocket = null
                    isConnecting = false
                    
                    if (code != 1000) { // 1000 = normal closure
                        scheduleReconnect()
                    }
                }
            })
            
        } catch (e: Exception) {
            isConnecting = false
            Log.e(TAG, "Failed to create WebSocket", e)
            listeners.forEach { it.onError(e) }
            scheduleReconnect()
        }
    }
    
    private fun scheduleReconnect() {
        if (reconnectAttempts >= maxReconnectAttempts) {
            Log.w(TAG, "Max reconnect attempts reached")
            listeners.forEach { it.onDisconnected("Max retries exceeded") }
            return
        }
        
        val backoffMs = initialBackoffMs * (backoffMultiplier.pow(reconnectAttempts))
        reconnectAttempts++
        
        Log.d(TAG, "Reconnecting in ${backoffMs}ms (attempt $reconnectAttempts/$maxReconnectAttempts)")
        
        // Schedule reconnect with exponential backoff
        Handler(Looper.getMainLooper()).postDelayed({
            connect()
        }, backoffMs)
    }
    
    private fun startPingPong() {
        Handler(Looper.getMainLooper()).postDelayed({
            if (webSocket?.send("ping") == true) {
                startPingPong()
            }
        }, 30000) // Ping every 30 seconds
    }
    
    private fun parseWebSocketEvent(text: String): WebSocketEvent {
        val json = JSONObject(text)
        return when (json.getString("type")) {
            "message_sent" -> WebSocketEvent.MessageSent(
                chatId = json.getString("chat_id"),
                messageId = json.getString("message_id"),
                seqNo = json.getInt("seq_no")
            )
            "message_delivered" -> WebSocketEvent.MessageDelivered(
                chatId = json.getString("chat_id"),
                messageId = json.getString("message_id"),
                deliveredAt = json.getLong("delivered_at")
            )
            "message_read" -> WebSocketEvent.MessageRead(
                chatId = json.getString("chat_id"),
                messageId = json.getString("message_id"),
                readBy = json.getString("read_by"),
                readAt = json.getLong("read_at")
            )
            "typing_indicator" -> WebSocketEvent.TypingIndicator(
                chatId = json.getString("chat_id"),
                userId = json.getString("user_id"),
                isTyping = json.getBoolean("is_typing")
            )
            "user_online_status" -> WebSocketEvent.UserOnlineStatus(
                userId = json.getString("user_id"),
                isOnline = json.getBoolean("is_online"),
                lastSeen = json.optLong("last_seen")
            )
            else -> throw IllegalArgumentException("Unknown event type")
        }
    }
    
    fun disconnect() {
        webSocket?.close(1000, "Client disconnecting")
        webSocket = null
        isConnecting = false
    }
    
    fun sendTypingIndicator(chatId: String, isTyping: Boolean) {
        val message = JSONObject().apply {
            put("type", "typing_indicator")
            put("chat_id", chatId)
            put("is_typing", isTyping)
        }
        webSocket?.send(message.toString())
    }
    
    companion object {
        private const val TAG = "WebSocketManager"
    }
}
```

### 3️⃣ ChatRepository - Локальная База Данных

```kotlin
// repository/ChatRepository.kt
class ChatRepository(
    private val chatDao: ChatDao,
    private val messageDao: MessageDao,
    private val apiClient: ApiClient
) {
    
    suspend fun syncChats(forceRefresh: Boolean = false): Result<List<Chat>> = runCatching {
        if (forceRefresh) {
            // Fetch from server
            val response = apiClient.get("/v1/chats")
            val chats = response.getOrThrow()
            
            // Save to local DB
            chats.forEach { chat ->
                chatDao.insert(chat)
            }
            
            return Result.success(chats)
        } else {
            // Return from local DB, but sync in background
            val localChats = chatDao.getAll()
            
            // Background sync
            apiClient.get("/v1/chats")
                .onSuccess { remoteChats ->
                    remoteChats.forEach { chat -> chatDao.insert(chat) }
                }
            
            return Result.success(localChats)
        }
    }
    
    suspend fun createDirectChat(contactId: String): Result<Chat> = runCatching {
        val response = apiClient.post(
            "/v1/chats",
            mapOf(
                "type" to "direct",
                "member_ids" to listOf(contactId)
            )
        )
        
        val chat = response.getOrThrow()
        chatDao.insert(chat)
        
        return Result.success(chat)
    }
    
    suspend fun sendMessage(
        chatId: String,
        body: String,
        clientMessageId: String = UUID.randomUUID().toString()
    ): Result<Message> = runCatching {
        // Optimistic update - save locally first
        val message = Message(
            id = "",
            chatId = chatId,
            senderId = "",
            clientMessageId = clientMessageId,
            body = body,
            attachmentIds = emptyList(),
            seqNo = 0,
            statuses = emptyMap(),
            createdAt = System.currentTimeMillis(),
            isSynced = false
        )
        
        messageDao.insert(message)
        
        // Then sync to server
        val response = apiClient.post(
            "/v1/chats/$chatId/messages",
            mapOf(
                "client_message_id" to clientMessageId,
                "body" to body
            )
        )
        
        val syncedMessage = response.getOrThrow()
        messageDao.insert(syncedMessage.copy(isSynced = true))
        
        return Result.success(syncedMessage)
    }
    
    suspend fun getMessages(
        chatId: String,
        afterSeq: Int = 0,
        limit: Int = 50
    ): Result<List<Message>> = runCatching {
        // First return cached
        val cached = messageDao.getForChat(chatId, limit)
        
        // Then fetch from server
        val response = apiClient.get(
            "/v1/chats/$chatId/messages?after_seq=$afterSeq&limit=$limit"
        )
        
        response.onSuccess { messages ->
            messages.forEach { messageDao.insert(it) }
        }
        
        return Result.success(cached)
    }
    
    suspend fun markAsRead(chatId: String): Result<Unit> = runCatching {
        apiClient.post(
            "/v1/chats/$chatId/read",
            emptyMap<String, Any>()
        )
        return Result.success(Unit)
    }
}
```

---

## 🧪 Тестирование на Android

### Локальное Тестирование (Unit Tests)

```kotlin
// test/kotlin/com/taxicore/service/AuthManagerTest.kt
@RunWith(AndroidTestRunner::class)
class AuthManagerTest {
    
    @get:Rule
    val instantExecutorRule = InstantTaskExecutorRule()
    
    private lateinit var authManager: AuthManager
    private lateinit var mockContext: Context
    
    @Before
    fun setup() {
        mockContext = mockk(relaxed = true)
        authManager = AuthManager(mockContext)
    }
    
    @Test
    fun `should request OTP successfully`() = runTest {
        // Given
        val phone = "+79991234567"
        
        // When
        val result = authManager.requestOTP(phone)
        
        // Then
        assertThat(result).isNotEmpty()
    }
    
    @Test
    fun `should verify code successfully`() = runTest {
        // Given
        val phone = "+79991234567"
        val code = "123456"
        
        // When
        val result = authManager.verifyCode(phone, code, "iPhone 14")
        
        // Then
        assertThat(result.isSuccess).isTrue()
        assertThat(result.getOrNull()?.userId).isNotEmpty()
        assertThat(authManager.isLoggedIn()).isTrue()
    }
    
    @Test
    fun `should refresh token successfully`() = runTest {
        // Precondition: already logged in
        // Given
        val refreshToken = "test_refresh_token"
        
        // When
        val result = authManager.refreshToken()
        
        // Then
        assertThat(result.isSuccess).isTrue()
    }
}
```

### Инструментальные Тесты (Instrumentation)

```kotlin
// androidTest/kotlin/com/taxicore/ui/ChatListActivityTest.kt
@RunWith(AndroidJUnit4::class)
class ChatListActivityTest {
    
    @get:Rule
    val activityRule = ActivityScenarioRule(ChatListActivity::class.java)
    
    @Test
    fun shouldDisplayChatList() {
        onView(withId(R.id.chat_list_recycler_view))
            .check(matches(isDisplayed()))
    }
    
    @Test
    fun shouldOpenChatOnItemClick() {
        // Click first chat item
        onView(first(withId(R.id.chat_item)))
            .perform(click())
        
        // Verify chat detail is shown
        onView(withId(R.id.chat_detail_container))
            .check(matches(isDisplayed()))
    }
}
```

---

## 📡 API Flow для Android

### 1️⃣ Аутентификация (SMS OTP)

```kotlin
// Step 1: Request OTP
POST /v1/auth/send-sms-code
{
  "phone": "+79991234567"
}
Response: {
  "challenge_id": "challenge_abc123"
}

// Step 2: Verify Code
POST /v1/auth/verify-code
{
  "phone": "+79991234567",
  "code": "123456",
  "device_name": "Samsung Galaxy S24",
  "device_platform": "android"
}
Response: {
  "access_token": "eyJhbGc...",
  "refresh_token": "refresh_xyz...",
  "user_id": "user_123",
  "expires_in": 86400
}
```

### 2️⃣ Получение Списка Чатов

```kotlin
GET /v1/chats
Headers: Authorization: Bearer <access_token>
Response: {
  "items": [
    {
      "chat": {
        "id": "chat_123",
        "type": "direct",
        "title": "",
        "member_ids": ["user1", "user2"],
        "created_at": "2026-05-04T13:55:58Z"
      },
      "last_message": {
        "id": "msg_123",
        "body": "Hello",
        "created_at": "2026-05-04T13:55:58Z"
      },
      "unread_count": 1
    }
  ]
}
```

### 3️⃣ Отправка Сообщения

```kotlin
POST /v1/chats/{chatId}/messages
Headers: Authorization: Bearer <access_token>
{
  "client_message_id": "msg_abc123",
  "body": "Hello from Android!"
}
Response: {
  "id": "msg_server_123",
  "chat_id": "chat_123",
  "sender_id": "user_123",
  "client_message_id": "msg_abc123",
  "body": "Hello from Android!",
  "seq_no": 5,
  "statuses": {
    "user1": "sent",
    "user2": "sent"
  },
  "created_at": "2026-05-04T13:56:58Z"
}
```

### 4️⃣ WebSocket Подключение

```kotlin
WebSocket: ws://localhost:8080/ws?device_id=abc123
Headers: Authorization: Bearer <access_token>

// Receive message event:
{
  "type": "message_sent",
  "chat_id": "chat_123",
  "message_id": "msg_123",
  "seq_no": 6
}

// Receive delivery status:
{
  "type": "message_delivered",
  "chat_id": "chat_123",
  "message_id": "msg_123",
  "delivered_at": 1714838158000
}
```

---

## ⚙️ Конфигурация в AndroidManifest.xml

```xml
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    
    <!-- Required Permissions -->
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.CAMERA" />
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    <uses-permission android:name="android.permission.CHANGE_NETWORK_STATE" />
    
    <!-- Optional: For background sync -->
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    
    <application
        android:allowBackup="false"
        android:icon="@mipmap/ic_launcher"
        android:label="@string/app_name"
        android:theme="@style/AppTheme">
        
        <!-- Activities -->
        <activity
            android:name=".ui.auth.LoginActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
        
        <activity
            android:name=".ui.chat.ChatListActivity"
            android:exported="false" />
        
        <activity
            android:name=".ui.chat.ChatDetailActivity"
            android:exported="false" />
        
        <!-- Services -->
        <service
            android:name=".service.MessengerService"
            android:exported="false"
            android:foregroundServiceType="dataSync" />
        
        <!-- Content Providers (if needed) -->
        <provider
            android:name=".database.ChatProvider"
            android:authorities="com.taxicore.provider"
            android:exported="false" />
        
    </application>
</manifest>
```

---

## 🚀 Quick Start для Android

### 1. Клонирование и Настройка

```bash
cd examples/android-client
# Откройте в Android Studio
# File -> Open -> examples/android-client

# Синхронизируйте Gradle
./gradlew sync
```

### 2. Конфигурация Сервера

```kotlin
// BuildConfig.kt или build.gradle.kts
buildTypes {
    debug {
        buildConfigField("String", "API_BASE_URL", "\"http://10.0.2.2:8080\"")
        // 10.0.2.2 - это адрес host machine в Android emulator
    }
    release {
        buildConfigField("String", "API_BASE_URL", "\"https://api.example.com\"")
    }
}
```

### 3. Запуск на Эмуляторе

```bash
# Включите эмулятор
emulator -avd Pixel_5_API_34 &

# Запустите приложение
./gradlew installDebug
./gradlew connectedAndroidTest
```

### 4. Тестирование на Реальном Устройстве

```bash
# Подключите Android устройство через USB
# Включите Developer Mode и USB Debugging

adb devices  # Проверьте что устройство видно

./gradlew installDebug
# или нажмите Run в Android Studio
```

---

## 🧪 Сценарии Тестирования

### Сценарий 1: Аутентификация
- [ ] Запустить приложение
- [ ] Ввести номер телефона
- [ ] Получить OTP код
- [ ] Ввести 6-значный код
- [ ] Должна произойти аутентификация
- [ ] Сохраниться токен в SharedPreferences
- [ ] Открыться экран списка чатов

### Сценарий 2: Создание Чата
- [ ] Быть авторизованным
- [ ] Нажать "New Chat"
- [ ] Ввести номер телефона контакта
- [ ] Создать direct chat
- [ ] Чат должен появиться в списке

### Сценарий 3: Отправка Сообщения
- [ ] Открыть чат
- [ ] Ввести сообщение
- [ ] Отправить
- [ ] Сообщение должно появиться локально (optimistic)
- [ ] После синхронизации - получить ID с сервера
- [ ] Отобразить статус доставки

### Сценарий 4: WebSocket Real-time
- [ ] Открыть два устройства (или два приложения)
- [ ] Alice отправляет сообщение Bob'у
- [ ] Bob должен получить событие в real-time через WebSocket
- [ ] Разорвать подключение - WebSocket должен переподключиться
- [ ] После переподключения - получить все пропущенные события

### Сценарий 5: Offline Mode
- [ ] Включить Airplane Mode
- [ ] Попытаться отправить сообщение
- [ ] Сообщение должно сохраниться локально
- [ ] Отключить Airplane Mode
- [ ] Сообщение должно синхронизироваться
- [ ] Должен получить подтверждение доставки

---

## 🐛 Частые Проблемы и Решения

### Problem 1: WebSocket подключение не работает
```kotlin
// ❌ Неправильно: Token в URL
ws://localhost:8080/ws?access_token=token_here

// ✅ Правильно: Authorization header
val request = Request.Builder()
    .url("ws://localhost:8080/ws?device_id=$deviceId")
    .addHeader("Authorization", "Bearer $token")
    .build()
```

### Problem 2: CORS ошибки при работе
```
// Сервер должен иметь правильно настроенный CORS
Access-Control-Allow-Origin: *
Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS
Access-Control-Allow-Headers: Content-Type, Authorization
```

### Problem 3: Certificate Pinning
```kotlin
// Для production - добавить certificate pinning
val certificatePinner = CertificatePinner.Builder()
    .add("api.example.com", "sha256/...")
    .build()

OkHttpClient.Builder()
    .certificatePinner(certificatePinner)
    .build()
```

### Problem 4: Optimistic Updates Inconsistency
```kotlin
// Если optimistic update не совпадает с response:
// 1. Откатить локальное изменение
// 2. Отобразить message из response
// 3. Синхронизировать локальную БД

if (localMessage.clientMessageId == serverResponse.clientMessageId) {
    // Обновить с данными с сервера
    messageDao.update(serverResponse.copy(isSynced = true))
}
```

---

## 📊 Метрики для Мониторинга

На сервере - добавить метрики:
```go
// metrics/registry.go
- http_request_duration_seconds[endpoint, method, status]
- websocket_active_connections
- websocket_reconnect_count[user_id]
- message_send_duration_seconds
- message_delivery_latency_ms
```

На клиенте - отправлять telemetry:
```kotlin
// Analytics для мониторинга
sendAnalytics(
    event = "message_sent",
    duration = System.currentTimeMillis() - startTime,
    isSynced = true,
    hasError = false
)
```

---

## ✅ Чек-лист Перед Release

- [ ] Все функции работают offline
- [ ] WebSocket переподключение работает
- [ ] Нет утечек памяти
- [ ] Оптимизированы изображения (thumbnails)
- [ ] Добавлено обновление для давних версий API
- [ ] Протестировано на 4.0+ API levels
- [ ] Сертификат установлен для production
- [ ] Analytics настроены
- [ ] Crash reporting настроен (Firebase Crashlytics)
- [ ] Battery usage оптимизирован (не хлопочет зря)

