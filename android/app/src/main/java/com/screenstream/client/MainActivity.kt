package com.screenstream.client

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.foundation.BorderStroke
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.DataInputStream
import java.net.InetSocketAddress
import java.net.Socket

private val BrandPurple = Color(0xFF7C5CFF)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        setContent { ScreenStreamApp() }
    }
}

@Composable
private fun ScreenStreamApp() {
    val dark = isSystemInDarkTheme()
    val colors = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        if (dark) dynamicDarkColorScheme(androidx.compose.ui.platform.LocalContext.current)
        else dynamicLightColorScheme(androidx.compose.ui.platform.LocalContext.current)
    } else if (dark) {
        darkColorScheme(primary = BrandPurple, background = Color(0xFF171720), surface = Color(0xFF22222E))
    } else {
        lightColorScheme(primary = BrandPurple, background = Color(0xFFF7F6FB), surface = Color.White)
    }
    MaterialTheme(colorScheme = colors) {
        ScreenStreamContent()
    }
}

@Composable
private fun ScreenStreamContent() {
    val scope = rememberCoroutineScope()
    var address by remember { mutableStateOf("") }
    var requestedAddress by remember { mutableStateOf<String?>(null) }
    var validationError by remember { mutableStateOf("") }
    var status by remember { mutableStateOf("Ожидание подключения") }
    var connecting by remember { mutableStateOf(false) }
    var watching by remember { mutableStateOf(false) }
    var controlsVisible by remember { mutableStateOf(true) }
    var currentBitmap by remember { mutableStateOf<Bitmap?>(null) }
    var measuredFps by remember { mutableIntStateOf(0) }
    var lastFrameTime by remember { mutableLongStateOf(0L) }

    fun stopViewing() {
        requestedAddress = null
        watching = false
        connecting = false
        currentBitmap?.recycle()
        currentBitmap = null
        status = "Ожидание подключения"
    }

    BackHandler(enabled = watching) { stopViewing() }

    LaunchedEffect(requestedAddress) {
        val target = requestedAddress ?: return@LaunchedEffect
        var waitMillis = 1000L
        var frameCounter = 0
        var fpsWindowStart = System.currentTimeMillis()
        while (isActive) {
            var socket: Socket? = null
            try {
                val connection = withContext(Dispatchers.IO) {
                    Socket().apply {
                        connect(InetSocketAddress(target.substringBeforeLast(':').substringAfterLast('@'), target.substringAfterLast(':').toInt()), 4000)
                        soTimeout = 3000
                    }
                }
                socket = connection
                connecting = false
                status = "Подключено"
                waitMillis = 1000L
                withContext(Dispatchers.IO) {
                    connection.use { connected ->
                        val input = DataInputStream(connected.getInputStream())
                        while (isActive) {
                            val length = input.readInt()
                            if (length !in 1..(8 * 1024 * 1024)) throw java.io.IOException("Некорректный размер кадра")
                            val bytes = ByteArray(length)
                            input.readFully(bytes)
                            val decoded = BitmapFactory.decodeByteArray(bytes, 0, length)
                                ?: throw java.io.IOException("Не удалось декодировать кадр")
                            withContext(Dispatchers.Main) {
                                currentBitmap?.recycle()
                                currentBitmap = decoded
                                lastFrameTime = System.currentTimeMillis()
                                frameCounter++
                                val now = System.currentTimeMillis()
                                if (now - fpsWindowStart >= 1000) {
                                    measuredFps = frameCounter * 1000 / (now - fpsWindowStart).toInt().coerceAtLeast(1)
                                    frameCounter = 0
                                    fpsWindowStart = now
                                }
                                status = "Подключено"
                            }
                        }
                    }
                }
            } catch (cancelled: kotlinx.coroutines.CancellationException) {
                socket?.close()
                throw cancelled
            } catch (problem: Exception) {
                socket?.close()
                connecting = true
                status = "Соединение потеряно · переподключение"
                delay(waitMillis)
                waitMillis = (waitMillis * 2).coerceAtMost(15000L)
            }
        }
    }

    LaunchedEffect(watching, lastFrameTime) {
        if (watching) {
            delay(3000)
            if (System.currentTimeMillis() - lastFrameTime < 3000) controlsVisible = false
            else controlsVisible = true
        }
    }

    if (!watching) {
        ConnectionScreen(
            address = address,
            error = validationError,
            connecting = connecting,
            onAddressChange = { address = it; validationError = "" },
            onConnect = {
                val input = address.trim()
                val host = input.substringBeforeLast(':', input)
                val port = if (input.contains(':')) input.substringAfterLast(':').toIntOrNull() else 5050
                val validHost = host.split('.').size == 4 && host.split('.').all { part -> part.toIntOrNull()?.let { value -> value in 0..255 } == true }
                if (!validHost || port == null || port !in 1..65535) {
                    validationError = "Введите адрес компьютера, например 192.168.1.10:5050"
                } else {
                    address = "$host:$port"
                    validationError = ""
                    requestedAddress = "$host:$port"
                    connecting = true
                    watching = true
                    controlsVisible = true
                    scope.launch { delay(4000); if (currentBitmap == null) status = "Подключение к компьютеру…" }
                }
            }
        )
    } else {
        ViewerScreen(
            bitmap = currentBitmap,
            status = status,
            fps = measuredFps,
            connecting = connecting,
            controlsVisible = controlsVisible,
            onShowControls = { controlsVisible = true },
            onHideControls = { controlsVisible = false },
            onBack = { stopViewing() }
        )
    }
}

@Composable
private fun ConnectionScreen(
    address: String,
    error: String,
    connecting: Boolean,
    onAddressChange: (String) -> Unit,
    onConnect: () -> Unit
) {
    Column(
        modifier = Modifier.fillMaxSize()
            .background(MaterialTheme.colorScheme.background)
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp, vertical = 28.dp),
        verticalArrangement = Arrangement.Center
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            AppMark(Modifier.size(46.dp))
            Column {
                Text("SCREEN STREAM", color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold, letterSpacing = 1.8.sp, fontSize = 13.sp)
                Text("Экран компьютера на телефоне", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 12.sp)
            }
        }
        Spacer(Modifier.height(38.dp))
        Text("Экран ПК. На телефоне.", fontSize = 32.sp, lineHeight = 38.sp, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.onBackground)
        Spacer(Modifier.height(10.dp))
        Text("Передавайте изображение по кабелю или локальной Wi‑Fi сети — напрямую, без облака.", fontSize = 15.sp, lineHeight = 22.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.height(28.dp))
        Card(
            shape = RoundedCornerShape(22.dp),
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.55f)),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
            elevation = CardDefaults.cardElevation(defaultElevation = 1.dp)
        ) {
            Column(Modifier.padding(20.dp)) {
                Text("ПОДКЛЮЧЕНИЕ", color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold, fontSize = 11.sp, letterSpacing = 1.3.sp)
                Spacer(Modifier.height(16.dp))
                OutlinedTextField(
                    value = address,
                    onValueChange = onAddressChange,
                    label = { Text("IP-адрес и порт") },
                    placeholder = { Text("192.168.1.10:5050") },
                    singleLine = true,
                    isError = error.isNotEmpty(),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(14.dp)
                )
                if (error.isNotEmpty()) {
                    Text(error, color = MaterialTheme.colorScheme.error, fontSize = 13.sp, modifier = Modifier.padding(top = 7.dp))
                }
                Spacer(Modifier.height(16.dp))
                Button(
                    onClick = onConnect,
                    enabled = !connecting,
                    modifier = Modifier.fillMaxWidth().height(52.dp),
                    shape = RoundedCornerShape(15.dp)
                ) {
                    Text(if (connecting) "Подключение…" else "Подключиться", fontWeight = FontWeight.SemiBold, fontSize = 15.sp)
                }
            }
        }
        Spacer(Modifier.height(16.dp))
        Card(
            shape = RoundedCornerShape(18.dp),
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.45f)),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface.copy(alpha = 0.72f))
        ) {
            Column(Modifier.padding(horizontal = 18.dp, vertical = 15.dp)) {
                Text("ПО КАБЕЛЮ", color = MaterialTheme.colorScheme.onSurface, fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
                Spacer(Modifier.height(4.dp))
                Text("Включите USB-модем на телефоне, запустите сервер на ПК и введите его RNDIS-адрес.", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 12.sp, lineHeight = 18.sp)
            }
        }
        Spacer(Modifier.height(16.dp))
        Text("Прямое соединение · без интернета · трафик не зашифрован", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 11.sp, lineHeight = 16.sp)
    }
}

@Composable
private fun AppMark(modifier: Modifier = Modifier) {
    androidx.compose.foundation.Canvas(modifier) {
        val round = androidx.compose.ui.geometry.CornerRadius(size.width * 0.28f)
        drawRoundRect(color = BrandPurple, cornerRadius = round)
        val inset = size.width * 0.24f
        drawRoundRect(
            color = Color.White,
            topLeft = androidx.compose.ui.geometry.Offset(inset, inset),
            size = androidx.compose.ui.geometry.Size(size.width - inset * 2, size.height - inset * 2),
            cornerRadius = androidx.compose.ui.geometry.CornerRadius(size.width * 0.09f),
            style = androidx.compose.ui.graphics.drawscope.Stroke(width = size.width * 0.055f)
        )
        drawLine(Color.White, androidx.compose.ui.geometry.Offset(size.width * 0.36f, size.height * 0.67f), androidx.compose.ui.geometry.Offset(size.width * 0.48f, size.height * 0.53f), size.width * 0.055f)
        drawLine(Color.White, androidx.compose.ui.geometry.Offset(size.width * 0.48f, size.height * 0.53f), androidx.compose.ui.geometry.Offset(size.width * 0.65f, size.height * 0.69f), size.width * 0.055f)
    }
}

@Composable
private fun ViewerScreen(
    bitmap: Bitmap?,
    status: String,
    fps: Int,
    connecting: Boolean,
    controlsVisible: Boolean,
    onShowControls: () -> Unit,
    onHideControls: () -> Unit,
    onBack: () -> Unit
) {
    Box(Modifier.fillMaxSize().background(Color.Black).clickable(onClick = onShowControls)) {
        bitmap?.let {
            Image(it.asImageBitmap(), contentDescription = "Трансляция экрана", modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Fit)
        }
        if (bitmap == null || connecting) {
            Column(
                modifier = Modifier.align(Alignment.Center).background(Color(0xE61B1B26), RoundedCornerShape(22.dp)).padding(horizontal = 26.dp, vertical = 22.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                CircularProgressIndicator(color = BrandPurple, modifier = Modifier.size(30.dp), strokeWidth = 3.dp)
                Spacer(Modifier.height(14.dp))
                Text(if (bitmap == null) status else "Связь прервана · переподключаемся", color = Color.White, fontWeight = FontWeight.Medium)
            }
        }
        AnimatedVisibility(visible = controlsVisible, enter = fadeIn(), exit = fadeOut(), modifier = Modifier.align(Alignment.TopCenter)) {
            Row(
                modifier = Modifier.padding(18.dp).background(Color(0xE61B1B26), RoundedCornerShape(50.dp)).padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(9.dp)
            ) {
                androidx.compose.foundation.Canvas(Modifier.size(8.dp)) {
                    drawCircle(if (connecting) Color(0xFFFFB85C) else Color(0xFF70D5A0))
                }
                Text(if (connecting) "ПЕРЕПОДКЛЮЧЕНИЕ" else "ТРАНСЛЯЦИЯ АКТИВНА", color = Color.White, fontWeight = FontWeight.SemiBold, fontSize = 11.sp, letterSpacing = 0.8.sp)
                Text("·", color = Color.White.copy(alpha = 0.55f))
                Text("$fps FPS", color = Color.White.copy(alpha = 0.8f), fontSize = 12.sp)
            }
        }
        AnimatedVisibility(visible = controlsVisible, enter = fadeIn(), exit = fadeOut(), modifier = Modifier.align(Alignment.BottomCenter)) {
            Card(
                modifier = Modifier.fillMaxWidth().padding(16.dp),
                shape = RoundedCornerShape(22.dp),
                border = BorderStroke(1.dp, Color.White.copy(alpha = 0.12f)),
                colors = CardDefaults.cardColors(containerColor = Color(0xE61B1B26)),
                elevation = CardDefaults.cardElevation(defaultElevation = 0.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    TextButton(onClick = onBack, colors = ButtonDefaults.textButtonColors(contentColor = Color.White)) {
                        Text("Назад", fontWeight = FontWeight.SemiBold)
                    }
                    Text(status, color = Color.White.copy(alpha = 0.72f), fontSize = 12.sp, maxLines = 1)
                    TextButton(onClick = onHideControls, colors = ButtonDefaults.textButtonColors(contentColor = Color.White)) {
                        Text("Скрыть", fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
    }
}
