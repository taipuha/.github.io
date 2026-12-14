package com.screenstream.client

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.layout.ContentScale
import androidx.compose.foundation.Image
import kotlinx.coroutines.*
import java.net.Socket
import java.io.DataInputStream
import android.graphics.BitmapFactory
import android.view.WindowManager

private val Purple=Color(0xFF7C5CFF)
class MainActivity:ComponentActivity(){ override fun onCreate(savedInstanceState:Bundle?){super.onCreate(savedInstanceState);window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);setContent { ScreenStreamApp() }} }

@Composable private fun ScreenStreamApp(){
 val dark= androidx.compose.foundation.isSystemInDarkTheme(); val scheme=if(dark) darkColorScheme(primary=Purple,background=Color(0xFF1E1E2E),surface=Color(0xFF272738)) else lightColorScheme(primary=Purple)
 MaterialTheme(colorScheme=scheme){ val scope= rememberCoroutineScope(); var host by remember{mutableStateOf("")};var error by remember{mutableStateOf("")};var viewing by remember{mutableStateOf(false)};var busy by remember{mutableStateOf(false)};var status by remember{mutableStateOf("Ожидание подключения")};var bitmap by remember{mutableStateOf<android.graphics.Bitmap?>(null)};var fps by remember{mutableIntStateOf(0)};var visible by remember{mutableStateOf(true)};var lastFrame by remember{mutableLongStateOf(0L)};var job by remember{mutableStateOf<Job?>(null)};var generation by remember{mutableIntStateOf(0)};var frameCount by remember{mutableIntStateOf(0)};var fpsWindow by remember{mutableLongStateOf(System.currentTimeMillis())}
 fun leave(){generation++;job?.cancel();job=null;bitmap?.recycle();bitmap=null;viewing=false;busy=false;status="Ожидание подключения"}
 BackHandler(viewing){leave()}
 if(!viewing){Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).padding(24.dp),verticalArrangement=Arrangement.Center){Text("SCREEN STREAM",color=Purple,fontWeight=FontWeight.Bold,letterSpacing=2.sp);Spacer(Modifier.height(26.dp));Text("Трансляция экрана",fontSize=30.sp,fontWeight=FontWeight.Bold);Spacer(Modifier.height(8.dp));Text("Подключитесь к компьютеру в той же Wi‑Fi сети.",color=MaterialTheme.colorScheme.onSurfaceVariant);Spacer(Modifier.height(28.dp));Card(shape=RoundedCornerShape(18.dp),colors=CardDefaults.cardColors(containerColor=MaterialTheme.colorScheme.surface)){Column(Modifier.padding(20.dp)){OutlinedTextField(value=host,onValueChange={host=it;error=""},label={Text("IP:порт")},placeholder={Text("192.168.1.10:5050")},singleLine=true,keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Decimal),isError=error.isNotEmpty(),modifier=Modifier.fillMaxWidth());if(error.isNotEmpty()){Text(error,color=MaterialTheme.colorScheme.error,fontSize=13.sp,modifier=Modifier.padding(top=6.dp))};Spacer(Modifier.height(16.dp));Button(onClick={val raw=host.trim().ifBlank{""};val parts=raw.split(":");val port=parts.getOrNull(1)?.toIntOrNull()?:5050;if(parts.size !in 1..2||parts[0].isBlank()||port !in 1..65535){error="Введите корректный адрес, например 192.168.1.10:5050"}else{host=parts[0]+":"+port;error="";viewing=true;busy=true;status="Подключение…";generation++;val g=generation;job=scope.launch{var delayMs=1000L;while(isActive&&g==generation){try{withContext(Dispatchers.IO){val s=Socket();s.connect(java.net.InetSocketAddress(parts[0],port),4000);s.soTimeout=15000;s.use { sock->val input=DataInputStream(sock.getInputStream());withContext(Dispatchers.Main){busy=false;status="Подключено"};delayMs=1000;while(isActive){val n=input.readInt();if(n<=0||n>8*1024*1024)throw java.io.IOException("Некорректный размер кадра");val bytes=ByteArray(n);input.readFully(bytes);val decoded=BitmapFactory.decodeByteArray(bytes,0,n)?:throw java.io.IOException("Не удалось декодировать кадр");withContext(Dispatchers.Main){bitmap?.recycle();bitmap=decoded;lastFrame=System.currentTimeMillis();frameCount++;val now=System.currentTimeMillis();if(now-fpsWindow>=1000){fps=frameCount*1000/(now-fpsWindow).toInt().coerceAtLeast(1);frameCount=0;fpsWindow=now};busy=false;status="Подключено"}}}}}catch(e:Exception){if(!isActive)break;withContext(Dispatchers.Main){busy=true;status="Соединение потеряно · повторное подключение"};delay(delayMs);delayMs=(delayMs*2).coerceAtMost(15000)}}}}},enabled=!busy,modifier=Modifier.fillMaxWidth(),shape=RoundedCornerShape(14.dp)){Text(if(busy)"Подключение…" else "Подключиться",fontWeight=FontWeight.SemiBold)};Spacer(Modifier.height(12.dp));Text("Трафик не зашифрован. Используйте только доверенную Wi‑Fi сеть.",fontSize=12.sp,color=MaterialTheme.colorScheme.onSurfaceVariant)}}}}
 else {LaunchedEffect(viewing){while(viewing){delay(3000);if(System.currentTimeMillis()-lastFrame>3000)visible=true else visible=false}};Box(Modifier.fillMaxSize().background(Color.Black).clickable{visible=true}){bitmap?.let{Image(it.asImageBitmap(),null,Modifier.fillMaxSize(),contentScale=ContentScale.Fit)};if(bitmap==null||busy)Box(Modifier.align(Alignment.Center).background(Color(0xCC1E1E2E),RoundedCornerShape(18.dp)).padding(horizontal=24.dp,vertical=18.dp)){Column(horizontalAlignment=Alignment.CenterHorizontally){CircularProgressIndicator(color=Purple,modifier=Modifier.size(28.dp));Spacer(Modifier.height(12.dp));Text(if(bitmap==null)status else "Повторное подключение…",color=Color.White)}};AnimatedVisibility(visible,enter=fadeIn(),exit=fadeOut(),modifier=Modifier.align(Alignment.TopCenter)){Row(Modifier.fillMaxWidth().padding(16.dp).background(Color(0xCC1E1E2E),RoundedCornerShape(16.dp)).padding(horizontal=12.dp,vertical=10.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.SpaceBetween){Text("Назад",color=Color.White,modifier=Modifier.clickable{leave()}.padding(8.dp));Text("$status · $fps FPS",color=Color.White,fontSize=13.sp);Text("Скрыть всё",color=Color.White,modifier=Modifier.clickable{visible=false}.padding(8.dp))}}} }
 }
}
