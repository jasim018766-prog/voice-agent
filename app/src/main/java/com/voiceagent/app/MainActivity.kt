package com.voiceagent.app

import android.Manifest
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                Surface(modifier = Modifier.fillMaxSize()) {
                    VoiceAgentScreen()
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VoiceAgentScreen(vm: AgentViewModel = viewModel()) {
    var showSettings by remember { mutableStateOf(false) }
    var typed by remember { mutableStateOf("") }
    val listState = rememberLazyListState()

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) { granted ->
        // Mic is required for voice; the rest degrade gracefully (dialer / SMS app fallbacks).
        if (granted[Manifest.permission.RECORD_AUDIO] == true) vm.toggleMic()
    }

    val allPermissions = arrayOf(
        Manifest.permission.RECORD_AUDIO,
        Manifest.permission.CALL_PHONE,
        Manifest.permission.SEND_SMS,
        Manifest.permission.READ_CONTACTS
    )

    LaunchedEffect(vm.messages.size) {
        if (vm.messages.isNotEmpty()) listState.animateScrollToItem(vm.messages.lastIndex)
    }
    LaunchedEffect(vm.hasApiKey) {
        if (!vm.hasApiKey) showSettings = true
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("VoiceAgent") },
                actions = {
                    IconButton(onClick = { showSettings = true }) {
                        Icon(Icons.Filled.Settings, contentDescription = "সেটিংস")
                    }
                }
            )
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .fillMaxSize()
                .padding(horizontal = 16.dp)
        ) {
            LazyColumn(
                state = listState,
                modifier = Modifier.weight(1f).fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (vm.messages.isEmpty()) {
                    item {
                        Text(
                            "মাইক বাটনে চাপ দিয়ে বলুন, যেমন:\n" +
                                "• \"রহিমকে কল করো\"\n" +
                                "• \"সকাল ৭টায় অ্যালার্ম দাও\"\n" +
                                "• \"হোয়াটসঅ্যাপ খোলো\"\n" +
                                "• \"আগামীকাল বিকেল ৫টায় মিটিং যোগ করো\"",
                            style = MaterialTheme.typography.bodyLarge,
                            modifier = Modifier.padding(top = 24.dp)
                        )
                    }
                }
                items(vm.messages) { msg -> Bubble(msg) }
            }

            if (vm.partialText.isNotEmpty()) {
                Text(
                    vm.partialText,
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.padding(vertical = 4.dp)
                )
            }

            Row(
                modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                OutlinedTextField(
                    value = typed,
                    onValueChange = { typed = it },
                    modifier = Modifier.weight(1f),
                    placeholder = { Text("অথবা এখানে লিখুন") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
                    keyboardActions = KeyboardActions(onSend = {
                        vm.submit(typed)
                        typed = ""
                    })
                )
                FloatingActionButton(
                    onClick = {
                        // Always (re)request: already-granted permissions return instantly.
                        // The launcher callback starts listening once the mic is granted.
                        if (vm.status != Status.Thinking) permissionLauncher.launch(allPermissions)
                    },
                    modifier = Modifier.size(64.dp),
                    shape = CircleShape
                ) {
                    when (vm.status) {
                        Status.Thinking -> CircularProgressIndicator(modifier = Modifier.size(28.dp))
                        Status.Listening -> Icon(Icons.Filled.Stop, contentDescription = "থামান")
                        Status.Idle -> Icon(Icons.Filled.Mic, contentDescription = "বলুন")
                    }
                }
            }
        }
    }

    vm.pendingConfirm?.let { request ->
        AlertDialog(
            onDismissRequest = { vm.answerConfirm(false) },
            title = { Text("নিশ্চিত করুন") },
            text = { Text(request.text) },
            confirmButton = { Button(onClick = { vm.answerConfirm(true) }) { Text("হ্যাঁ") } },
            dismissButton = { TextButton(onClick = { vm.answerConfirm(false) }) { Text("না") } }
        )
    }

    if (showSettings) {
        SettingsDialog(
            currentLanguage = vm.language,
            currentModel = vm.geminiModel,
            keyHint = vm.keyHint,
            hasKey = vm.hasApiKey,
            onSave = { key, lang, model ->
                vm.saveSettings(key, lang, model)
                showSettings = false
            },
            onDismiss = { if (vm.hasApiKey) showSettings = false }
        )
    }
}

@Composable
private fun Bubble(msg: ChatMessage) {
    Box(modifier = Modifier.fillMaxWidth(), contentAlignment = if (msg.fromUser) Alignment.CenterEnd else Alignment.CenterStart) {
        Text(
            msg.text,
            modifier = Modifier
                .widthIn(max = 300.dp)
                .background(
                    if (msg.fromUser) MaterialTheme.colorScheme.primaryContainer
                    else MaterialTheme.colorScheme.surfaceVariant,
                    RoundedCornerShape(16.dp)
                )
                .padding(horizontal = 14.dp, vertical = 10.dp),
            style = MaterialTheme.typography.bodyLarge
        )
    }
}

@Composable
private fun SettingsDialog(
    currentLanguage: String,
    currentModel: String,
    keyHint: String,
    hasKey: Boolean,
    onSave: (String, String, String) -> Unit,
    onDismiss: () -> Unit
) {
    var key by remember { mutableStateOf("") }
    var lang by remember { mutableStateOf(currentLanguage) }
    var model by remember { mutableStateOf(currentModel) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("সেটিংস") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                if (hasKey) Text("সেভ করা: $keyHint", style = MaterialTheme.typography.bodyMedium)
                OutlinedTextField(
                    value = key,
                    onValueChange = { key = it },
                    label = { Text(if (hasKey) "নতুন Gemini API key (ফাঁকা রাখলে আগেরটাই থাকবে)" else "Gemini API key (aistudio.google.com)") },
                    singleLine = true
                )
                OutlinedTextField(
                    value = model,
                    onValueChange = { model = it },
                    label = { Text("প্রথমে চেষ্টার মডেল (সীমা শেষ হলে অন্যগুলো নিজেই চলবে)") },
                    singleLine = true
                )
                Text("ভয়েসের ভাষা", style = MaterialTheme.typography.labelLarge)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    FilterChip(selected = lang == "bn-BD", onClick = { lang = "bn-BD" }, label = { Text("বাংলা") })
                    FilterChip(selected = lang == "en-US", onClick = { lang = "en-US" }, label = { Text("English") })
                }
            }
        },
        confirmButton = {
            Button(onClick = { onSave(key, lang, model) }, enabled = key.isNotBlank() || hasKey) { Text("সেভ") }
        },
        dismissButton = {
            if (hasKey) TextButton(onClick = onDismiss) { Text("বাতিল") }
        }
    )
}
