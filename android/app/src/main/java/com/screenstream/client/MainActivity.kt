package com.screenstream.client

import android.graphics.Bitmap
import android.graphics.BitmapFactory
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
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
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
    val colors = if (isSystemInDarkTheme()) {
        darkColorScheme(primary = BrandPurple, background = Color(0xFF1E1E2E), surface = Color(0xFF272738))
    } else {
        lightColorScheme(primary = BrandPurple)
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
        modifier = Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).padding(24.dp),
        verticalArrangement = Arrangement.Center
    ) {
        Text("SCREEN STREAM", color = BrandPurple, fontWeight = FontWeight.Bold, letterSpacing = 2.sp)
        Spacer(Modifier.height(24.dp))
        Text("Трансляция экрана", fontSize = 30.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(8.dp))
        Text("Соединение по USB-модему или в одной Wi‑Fi сети.", color = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.height(24.dp))
        Card(shape = RoundedCornerShape(18.dp), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)) {
            Column(Modifier.padding(20.dp)) {
                OutlinedTextField(
                    value = address,
                    onValueChange = onAddressChange,
                    label = { Text("IP:порт") },
                    placeholder = { Text("192.168.1.10:5050") },
                    singleLine = true,
                    isError = error.isNotEmpty(),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    modifier = Modifier.fillMaxWidth()
                )
                if (error.isNotEmpty()) {
                    Text(error, color = MaterialTheme.colorScheme.error, fontSize = 13.sp, modifier = Modifier.padding(top = 6.dp))
                }
                Spacer(Modifier.height(16.dp))
                Button(onClick = onConnect, enabled = !connecting, modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(14.dp)) {
                    Text(if (connecting) "Подключение…" else "Подключиться", fontWeight = FontWeight.SemiBold)
                }
                Spacer(Modifier.height(12.dp))
                Text("USB: включите USB-модем на телефоне. На ПК используйте адрес RNDIS из окна сервера. Трафик не зашифрован.", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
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
        bitmap?.let { Image(it.asImageBitmap(), contentDescription = "Трансляция экрана", modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Fit) }
        if (bitmap == null || connecting) {
            Column(
                modifier = Modifier.align(Alignment.Center).background(Color(0xCC1E1E2E), RoundedCornerShape(18.dp)).padding(horizontal = 24.dp, vertical = 18.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                CircularProgressIndicator(color = BrandPurple, modifier = Modifier.size(28.dp))
                Spacer(Modifier.height(12.dp))
                Text(if (bitmap == null) status else "Повторное подключение…", color = Color.White)
            }
        }
        AnimatedVisibility(visible = controlsVisible, enter = fadeIn(), exit = fadeOut(), modifier = Modifier.align(Alignment.TopCenter)) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(16.dp).background(Color(0xCC1E1E2E), RoundedCornerShape(16.dp)).padding(horizontal = 12.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text("Назад", color = Color.White, modifier = Modifier.clickable(onClick = onBack).padding(8.dp))
                Text("$status · $fps FPS", color = Color.White, fontSize = 13.sp)
                Text("Скрыть всё", color = Color.White, modifier = Modifier.clickable(onClick = onHideControls).padding(8.dp))
            }
        }
    }
}
