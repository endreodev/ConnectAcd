package com.ibyt.connect_acd

import android.Manifest
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import org.json.JSONObject
import android.util.Log
import android.widget.Toast
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // Permission request codes
    private val PERMISSION_REQUEST_CODE = 1001

    // DataWedge channel
    private val DATAWEDGE_CHANNEL = "com.symbol.datawedge.api"

    // Canal do servico de manutencao da sessao em segundo plano
    private val KEEPALIVE_CHANNEL = "com.ibyt.connect_acd/keepalive"

    // Canal dos logs: info do aparelho, crash nativo e gravacao em Downloads
    private val LOGS_CHANNEL = "com.ibyt.connect_acd/logs"

    // Perfil e acao do DataWedge derivados do pacote, para o app DEV
    // (com.ibyt.connect_acd.dev) e o de producao nao disputarem o mesmo
    // perfil no mesmo coletor. Producao mantem os nomes originais.
    private val isDevApp: Boolean get() = packageName.endsWith(".dev")
    private val scanAction: String get() = "$packageName.SCAN"
    private val profileName: String
        get() = if (isDevApp) "ConnectAcdDevProfile" else "ConnectAcdProfile"
    private var methodChannel: MethodChannel? = null

    // DataWedge broadcast receiver
    private var datawedgeReceiver: BroadcastReceiver? = null

    // Required permissions
    private val requiredPermissions = arrayOf(
        Manifest.permission.WRITE_EXTERNAL_STORAGE,
        Manifest.permission.READ_EXTERNAL_STORAGE
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.d("Permissions", "MainActivity onCreate - requesting permissions")
        requestRequiredPermissions()

        // Set up method channel for DataWedge communication
        flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
            methodChannel = MethodChannel(messenger, DATAWEDGE_CHANNEL)

            // Set up method call handler to receive calls from Flutter
            methodChannel?.setMethodCallHandler { call, result ->
                when (call.method) {
                    "com.symbol.datawedge.api.ACTION" -> {
                        handleDatawedgeAction(call.arguments as? Map<String, Any>, result)
                    }
                    else -> {
                        result.notImplemented()
                    }
                }
            }
        }

        // Canal dos logs (diagnostico remoto e download do log)
        installCrashHandler()
        flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
            MethodChannel(messenger, LOGS_CHANNEL).setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "deviceInfo" -> {
                            val info = packageManager.getPackageInfo(packageName, 0)
                            val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else @Suppress("DEPRECATION") info.versionCode.toLong()
                            result.success(mapOf(
                                "model" to Build.MODEL,
                                "manufacturer" to Build.MANUFACTURER,
                                "release" to Build.VERSION.RELEASE,
                                "sdk" to Build.VERSION.SDK_INT,
                                "versionName" to (info.versionName ?: ""),
                                "versionCode" to code
                            ))
                        }
                        "takeNativeCrash" -> {
                            val file = File(filesDir, CRASH_FILE)
                            if (file.exists()) {
                                val text = file.readText()
                                file.delete()
                                result.success(text)
                            } else {
                                result.success(null)
                            }
                        }
                        "saveToDownloads" -> {
                            val name = call.argument<String>("name") ?: "connectacd-log.txt"
                            val content = call.argument<String>("content") ?: ""
                            result.success(saveToDownloads(name, content))
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    Log.w("AppLog", "Falha no canal de logs: $e")
                    result.success(null)
                }
            }
        }

        // Canal do servico que mantem a sessao viva em segundo plano
        flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
            MethodChannel(messenger, KEEPALIVE_CHANNEL).setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        try {
                            ContextCompat.startForegroundService(
                                this,
                                Intent(this, ConnectionKeepAliveService::class.java)
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            Log.w("KeepAlive", "Falha ao iniciar o servico: $e")
                            result.success(false)
                        }
                    }
                    "stop" -> {
                        stopService(Intent(this, ConnectionKeepAliveService::class.java))
                        result.success(true)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        try {
                            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                            intent.data = Uri.parse("package:$packageName")
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            Log.w("KeepAlive", "Falha ao pedir isenção de bateria: $e")
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }

        // Set up DataWedge broadcast receiver
        setupDatawedgeBroadcastReceiver()

        // Enable DataWedge for this app
        enableDatawedge()

        setupDatawedgeIntentHandler()
    }

    private fun setupDatawedgeBroadcastReceiver() {
        datawedgeReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                Log.d("DataWedge", "Broadcast received - Action: ${intent?.action}")
                Log.d("DataWedge", "Intent extras: ${intent?.extras?.keySet()}")
                intent?.let { handleDatawedgeIntent(it) }
            }
        }

        // Register for both custom and standard DataWedge actions
        val filter = IntentFilter()
        filter.addAction(scanAction)
        filter.addAction("com.symbol.datawedge.api.NOTIFICATION_ACTION")
        filter.addAction("com.symbol.datawedge.api.RESULT_ACTION")
        filter.addCategory("android.intent.category.DEFAULT")
        // When registering a receiver dynamically on Android 13+ (API 33+),
        // the system requires that you explicitly declare whether the receiver
        // is exported or not. Use RECEIVER_NOT_EXPORTED to indicate that this
        // receiver is not available to other apps (it's only for this app).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(datawedgeReceiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            registerReceiver(datawedgeReceiver, filter, Context.RECEIVER_EXPORTED)
        }
        Log.d("DataWedge", "Broadcast receiver registered for multiple actions")
    }

    private fun enableDatawedge() {
        try {
            Log.d("DataWedge", "🔧 Initializing DataWedge service...")
            
            // Step 1: Enable DataWedge service
            val enableIntent = Intent()
            enableIntent.action = "com.symbol.datawedge.api.ACTION"
            enableIntent.putExtra("com.symbol.datawedge.api.ENABLE_DATAWEDGE", true)
            sendBroadcast(enableIntent)
            Log.d("DataWedge", "✅ DataWedge enable intent sent")

            // Step 2: Disable keyboard wedge for Profile0 (default profile)
            val disableKeyboardIntent = Intent()
            disableKeyboardIntent.action = "com.symbol.datawedge.api.ACTION"
            disableKeyboardIntent.putExtra("com.symbol.datawedge.api.SET_CONFIG", Bundle().apply {
                putString("PROFILE_NAME", "Profile0")
                putString("CONFIG_MODE", "UPDATE")
                putString("PROFILE_ENABLED", "false") // Disable default profile completely
            })
            sendBroadcast(disableKeyboardIntent)
            Log.d("DataWedge", "✅ Default Profile0 disabled")

            // Step 3: Create our custom profile with longer delay
            val handler = android.os.Handler(android.os.Looper.getMainLooper())
            handler.postDelayed({
                try {
                    createDatawedgeProfile()
                } catch (e: Exception) {
                    Log.e("DataWedge", "Error creating DataWedge profile: ${e.message}")
                }
            }, 1000)

        } catch (e: Exception) {
            Log.e("DataWedge", "❌ Error enabling DataWedge: ${e.message}")
        }
    }

    private fun createDatawedgeProfile() {
        try {
            Log.d("DataWedge", "🚀 Starting comprehensive DataWedge configuration")
            Log.d("DataWedge", "Profile name: $profileName")
            
            // Step 1: Create the profile (enableDatawedge already called in onCreate)
            val createProfileIntent = Intent()
            createProfileIntent.action = "com.symbol.datawedge.api.ACTION"
            createProfileIntent.putExtra("com.symbol.datawedge.api.CREATE_PROFILE", profileName)
            sendBroadcast(createProfileIntent)
            Log.d("DataWedge", "✅ Profile creation intent sent: $profileName")

            // Use a handler with proper looper and longer delays
            val handler = android.os.Handler(android.os.Looper.getMainLooper())
            
            // Step 2: Configure basic profile after 1.5s
            handler.postDelayed({
                try {
                    Log.d("DataWedge", "📝 Configuring basic profile settings...")
                    configureDatawedgeProfile(profileName)
                } catch (e: Exception) {
                    Log.e("DataWedge", "Error in profile configuration step: ${e.message}")
                }
            }, 1500)

        } catch (e: Exception) {
            Log.e("DataWedge", "Error creating DataWedge profile: ${e.message}")
        }
    }

    private fun configureDatawedgeProfile(profileName: String) {
        try {
            Log.d("DataWedge", "Configuring DataWedge profile: $profileName")
            
            // Step 1: Set basic profile configuration
            val configIntent = Intent()
            configIntent.action = "com.symbol.datawedge.api.ACTION"
            
            val mainConfig = Bundle()
            mainConfig.putString("PROFILE_NAME", profileName)
            mainConfig.putString("PROFILE_ENABLED", "true")
            mainConfig.putString("CONFIG_MODE", "CREATE_IF_NOT_EXIST")
            
            // App association - critical step
            val appConfig = Bundle()
            appConfig.putString("PACKAGE_NAME", packageName)
            appConfig.putStringArray("ACTIVITY_LIST", arrayOf("*"))
            mainConfig.putParcelableArray("APP_LIST", arrayOf(appConfig))
            
            configIntent.putExtra("com.symbol.datawedge.api.SET_CONFIG", mainConfig)
            sendBroadcast(configIntent)
            Log.d("DataWedge", "✅ Basic profile config sent for: $profileName")
            
            // Use a handler with proper delays
            val handler = android.os.Handler(android.os.Looper.getMainLooper())
            
            // Step 2: Configure barcode input after 1s
            handler.postDelayed({
                try {
                    Log.d("DataWedge", "📝 Configuring barcode input...")
                    configureBarcodeInput(profileName)
                } catch (e: Exception) {
                    Log.e("DataWedge", "Error in barcode config: ${e.message}")
                }
            }, 1000)
            
            // Step 3: Configure intent output after 2s
            handler.postDelayed({
                try {
                    Log.d("DataWedge", "📝 Configuring intent output...")
                    configureIntentOutput(profileName)
                } catch (e: Exception) {
                    Log.e("DataWedge", "Error in intent config: ${e.message}")
                }
            }, 2000)
            
            // Step 4: Disable keyboard output after 3s
            handler.postDelayed({
                try {
                    Log.d("DataWedge", "📝 Disabling keyboard output...")
                    disableKeyboardOutput(profileName)
                } catch (e: Exception) {
                    Log.e("DataWedge", "Error in keyboard config: ${e.message}")
                }
            }, 3000)
            
            // Step 5: Switch to profile after 4s
            handler.postDelayed({
                try {
                    Log.d("DataWedge", "📝 Switching to profile...")
                    switchToProfile(profileName)
                } catch (e: Exception) {
                    Log.e("DataWedge", "Error in switch profile: ${e.message}")
                }
            }, 4000)
            
        } catch (e: Exception) {
            Log.e("DataWedge", "Error configuring DataWedge profile: ${e.message}")
        }
    }

    private fun configureBarcodeInput(profileName: String) {
        try {
            val barcodeIntent = Intent()
            barcodeIntent.action = "com.symbol.datawedge.api.ACTION"
            
            val barcodeConfig = Bundle()
            barcodeConfig.putString("PROFILE_NAME", profileName)
            barcodeConfig.putString("CONFIG_MODE", "UPDATE")
            
            val barcodePlugin = Bundle()
            barcodePlugin.putString("PLUGIN_NAME", "BARCODE")
            barcodePlugin.putString("RESET_CONFIG", "true")
            
            val barcodeParams = Bundle()
            barcodeParams.putString("scanner_selection", "auto")
            barcodeParams.putString("scanner_input_enabled", "true")
            // Enable common barcode formats
            barcodeParams.putString("decoder_ean8", "true")
            barcodeParams.putString("decoder_ean13", "true") 
            barcodeParams.putString("decoder_code128", "true")
            barcodeParams.putString("decoder_code39", "true")
            barcodeParams.putString("decoder_upca", "true")
            barcodeParams.putString("decoder_upce0", "true")
            barcodeParams.putString("decoder_qrcode", "true")
            
            barcodePlugin.putBundle("PARAM_LIST", barcodeParams)
            barcodeConfig.putBundle("PLUGIN_CONFIG", barcodePlugin)
            
            barcodeIntent.putExtra("com.symbol.datawedge.api.SET_CONFIG", barcodeConfig)
            sendBroadcast(barcodeIntent)
            Log.d("DataWedge", "✅ Barcode input enabled for: $profileName")
        } catch (e: Exception) {
            Log.e("DataWedge", "Error configuring barcode input: ${e.message}")
        }
    }

    private fun configureIntentOutput(profileName: String) {
        try {
            val intentIntent = Intent()
            intentIntent.action = "com.symbol.datawedge.api.ACTION"
            
            val intentConfig = Bundle()
            intentConfig.putString("PROFILE_NAME", profileName)
            intentConfig.putString("CONFIG_MODE", "UPDATE")
            
            val intentPlugin = Bundle()
            intentPlugin.putString("PLUGIN_NAME", "INTENT")
            intentPlugin.putString("RESET_CONFIG", "true")
            
            val intentParams = Bundle()
            intentParams.putString("intent_output_enabled", "true")
            intentParams.putString("intent_action", scanAction)
            intentParams.putString("intent_delivery", "2") // Broadcast
            intentParams.putString("intent_category", "android.intent.category.DEFAULT")
            // Add these additional parameters for better compatibility
            intentParams.putString("intent_flag", "0")
            intentParams.putString("intent_extra_data_string", "com.symbol.datawedge.data_string")
            intentParams.putString("intent_extra_label_type", "com.symbol.datawedge.label_type")
            
            intentPlugin.putBundle("PARAM_LIST", intentParams)
            intentConfig.putBundle("PLUGIN_CONFIG", intentPlugin)
            
            intentIntent.putExtra("com.symbol.datawedge.api.SET_CONFIG", intentConfig)
            sendBroadcast(intentIntent)
            Log.d("DataWedge", "✅ Intent output configured: $scanAction")
        } catch (e: Exception) {
            Log.e("DataWedge", "Error configuring intent output: ${e.message}")
        }
    }

    private fun disableKeyboardOutput(profileName: String) {
        try {
            val keyboardIntent = Intent()
            keyboardIntent.action = "com.symbol.datawedge.api.ACTION"
            
            val keyboardConfig = Bundle()
            keyboardConfig.putString("PROFILE_NAME", profileName)
            keyboardConfig.putString("CONFIG_MODE", "UPDATE")
            
            val keyboardPlugin = Bundle()
            keyboardPlugin.putString("PLUGIN_NAME", "KEYSTROKE")
            keyboardPlugin.putString("RESET_CONFIG", "true")
            
            val keyboardParams = Bundle()
            keyboardParams.putString("keystroke_output_enabled", "false")
            
            keyboardPlugin.putBundle("PARAM_LIST", keyboardParams)
            keyboardConfig.putBundle("PLUGIN_CONFIG", keyboardPlugin)
            
            keyboardIntent.putExtra("com.symbol.datawedge.api.SET_CONFIG", keyboardConfig)
            sendBroadcast(keyboardIntent)
            Log.d("DataWedge", "✅ Keyboard output DISABLED for: $profileName")
        } catch (e: Exception) {
            Log.e("DataWedge", "Error disabling keyboard output: ${e.message}")
        }
    }

    private fun switchToProfile(profileName: String) {
        try {
            val switchIntent = Intent()
            switchIntent.action = "com.symbol.datawedge.api.ACTION"
            switchIntent.putExtra("com.symbol.datawedge.api.SWITCH_TO_PROFILE", profileName)
            sendBroadcast(switchIntent)
            Log.d("DataWedge", "✅ SWITCHED TO PROFILE: $profileName")
            Log.d("DataWedge", "🎉 DataWedge configuration COMPLETE - Ready for scanning")
        } catch (e: Exception) {
            Log.e("DataWedge", "Error switching to profile: ${e.message}")
        }
    }

    private fun setupDatawedgeIntentHandler() {
        // Handle incoming intents from DataWedge
        val intent = intent
        if (intent != null) {
            handleDatawedgeIntent(intent)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleDatawedgeIntent(intent)
    }

    private fun handleDatawedgeIntent(intent: Intent) {
        Log.d("DataWedge", "Handling intent action: ${intent.action}")
        
        when (intent.action) {
            scanAction -> {
                Log.d("DataWedge", "=== CUSTOM SCAN ACTION RECEIVED ===")
                
                // Log all available extras first
                intent.extras?.let { extras ->
                    Log.d("DataWedge", "Available extras:")
                    for (key in extras.keySet()) {
                        val value = extras.get(key)
                        Log.d("DataWedge", "  $key = '$value' (${value?.javaClass?.simpleName})")
                    }
                }
                
                val barcode = intent.getStringExtra("com.symbol.datawedge.data_string") ?: ""
                val symbology = intent.getStringExtra("com.symbol.datawedge.label_type") ?: ""
                
                // Try alternative key names
                val altBarcode = intent.getStringExtra("data") ?: ""
                val altData = intent.getStringExtra("barcode") ?: ""
                val altSource = intent.getStringExtra("source") ?: ""
                
                val finalBarcode = when {
                    barcode.isNotEmpty() -> barcode
                    altBarcode.isNotEmpty() -> altBarcode
                    altData.isNotEmpty() -> altData
                    else -> ""
                }
                
                Log.d("DataWedge", "Custom SCAN action - Final Barcode: '$finalBarcode' (${finalBarcode.length} chars), Symbology: '$symbology'")
                
                // Send even if empty for debugging
                sendBarcodeToFlutter(finalBarcode, symbology)
            }
            "com.symbol.datawedge.api.RESULT_ACTION" -> {
                // Handle standard DataWedge scan result
                val barcode = intent.getStringExtra("com.symbol.datawedge.data_string") ?: ""
                val symbology = intent.getStringExtra("com.symbol.datawedge.label_type") ?: ""

                // Also try alternative extra names that might be used
                val altBarcode = intent.getStringExtra("data") ?: ""
                val finalBarcode = if (barcode.isNotEmpty()) barcode else altBarcode

                Log.d("DataWedge", "RESULT_ACTION - Barcode: '$finalBarcode', Symbology: '$symbology'")

                if (finalBarcode.isNotEmpty()) {
                    sendBarcodeToFlutter(finalBarcode, symbology)
                } else {
                    Log.w("DataWedge", "RESULT_ACTION received but no barcode data found")
                    // Log all available extras for debugging
                    intent.extras?.let { extras ->
                        for (key in extras.keySet()) {
                            Log.d("DataWedge", "Extra: $key = ${extras.get(key)}")
                        }
                    }
                }
            }
            "com.symbol.datawedge.api.NOTIFICATION_ACTION" -> {
                val notificationType = intent.getStringExtra("com.symbol.datawedge.api.NOTIFICATION_TYPE")
                Log.d("DataWedge", "Notification received: $notificationType")
            }
            else -> {
                Log.w("DataWedge", "Unknown intent action: ${intent.action}")
            }
        }
    }

    private fun sendBarcodeToFlutter(barcode: String, symbology: String) {
        Log.d("DataWedge", "Sending to Flutter - Barcode: '$barcode' (${barcode.length} chars), Symbology: '$symbology'")
        
        // Send barcode data to Flutter
        methodChannel?.invokeMethod("onScanResult", mapOf(
            "data" to barcode,
            "symbology" to symbology
        ))
        
        Log.d("DataWedge", "Data sent to Flutter successfully")
    }

    private fun requestRequiredPermissions() {
        val permissionsToRequest = mutableListOf<String>()

        for (permission in requiredPermissions) {
            if (ContextCompat.checkSelfPermission(this, permission) != PackageManager.PERMISSION_GRANTED) {
                permissionsToRequest.add(permission)
            }
        }

        if (permissionsToRequest.isNotEmpty()) {
            Log.d("Permissions", "Requesting permissions: $permissionsToRequest")
            ActivityCompat.requestPermissions(
                this,
                permissionsToRequest.toTypedArray(),
                PERMISSION_REQUEST_CODE
            )
        } else {
            Log.d("Permissions", "All required permissions already granted")
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)

        if (requestCode == PERMISSION_REQUEST_CODE) {
            for (i in permissions.indices) {
                val permission = permissions[i]
                val granted = grantResults[i] == PackageManager.PERMISSION_GRANTED
                Log.d("Permissions", "Permission $permission: ${if (granted) "GRANTED" else "DENIED"}")

                if (!granted) {
                    Toast.makeText(
                        this,
                        "Permissão necessária: ${getPermissionDisplayName(permission)}",
                        Toast.LENGTH_LONG
                    ).show()
                }
            }
        }
    }

    /** Grava o crash nao tratado em arquivo antes do processo morrer; o app o envia na proxima abertura. */
    private fun installCrashHandler() {
        if (crashHandlerInstalled) return
        crashHandlerInstalled = true
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        val dir = filesDir
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            try {
                val stack = Log.getStackTraceString(error)
                val json = JSONObject()
                    .put("message", (error.message ?: error.javaClass.name).take(500))
                    .put("thread", thread.name)
                    .put("at", java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssZ", java.util.Locale.US).format(java.util.Date()))
                    .put("stack", stack.take(6000))
                File(dir, CRASH_FILE).writeText(json.toString())
            } catch (_: Throwable) {
            }
            previous?.uncaughtException(thread, error)
        }
    }

    /** Salva o texto em Downloads e devolve o caminho exibido, ou null se falhar. */
    private fun saveToDownloads(name: String, content: String): String? {
        val bytes = content.toByteArray(Charsets.UTF_8)
        return if (Build.VERSION.SDK_INT >= 29) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, name)
                put(MediaStore.Downloads.MIME_TYPE, "text/plain")
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: return null
            val out = contentResolver.openOutputStream(uri) ?: return null
            out.use { it.write(bytes) }
            "Downloads/$name"
        } else {
            val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            dir.mkdirs()
            File(dir, name).writeBytes(bytes)
            "Downloads/$name"
        }
    }

    companion object {
        private const val CRASH_FILE = "native_crash.json"
        @Volatile private var crashHandlerInstalled = false
    }

    override fun onDestroy() {
        super.onDestroy()
        // Unregister the broadcast receiver
        datawedgeReceiver?.let {
            unregisterReceiver(it)
            Log.d("DataWedge", "Broadcast receiver unregistered")
        }
    }

    private fun getPermissionDisplayName(permission: String): String {
        return when (permission) {
            Manifest.permission.WRITE_EXTERNAL_STORAGE -> "Armazenamento (escrita)"
            Manifest.permission.READ_EXTERNAL_STORAGE -> "Armazenamento (leitura)"
            else -> permission
        }
    }

    private fun handleDatawedgeAction(arguments: Map<String, Any>?, result: MethodChannel.Result) {
        try {
            when {
                arguments?.containsKey("com.symbol.datawedge.api.GET_VERSION_INFO") == true -> {
                    // Return version info
                    val versionInfo = mapOf(
                        "version" to "1.0.0",
                        "available" to true
                    )
                    result.success(versionInfo)
                    Log.d("DataWedge", "Version info requested")
                }
                arguments?.containsKey("com.symbol.datawedge.api.ENABLE_DATAWEDGE") == true -> {
                    // Enable DataWedge
                    val intent = Intent()
                    intent.action = "com.symbol.datawedge.api.ACTION"
                    intent.putExtra("com.symbol.datawedge.api.ENABLE_DATAWEDGE", true)
                    sendBroadcast(intent)
                    result.success("DataWedge enabled")
                    Log.d("DataWedge", "DataWedge enable command sent")
                }
                arguments?.containsKey("com.symbol.datawedge.api.SOFT_SCAN_TRIGGER") == true -> {
                    // Trigger a scan
                    val triggerIntent = Intent()
                    triggerIntent.action = "com.symbol.datawedge.api.ACTION"
                    triggerIntent.putExtra("com.symbol.datawedge.api.SOFT_SCAN_TRIGGER", "START_SCANNING")
                    sendBroadcast(triggerIntent)
                    result.success("Scan triggered")
                    Log.d("DataWedge", "Soft scan trigger sent")
                }
                arguments?.containsKey("RECREATE_PROFILE") == true -> {
                    // Recreate the DataWedge profile
                    createDatawedgeProfile()
                    result.success("Profile recreation started")
                    Log.d("DataWedge", "Profile recreation initiated")
                }
                arguments?.containsKey("TEST_BROADCAST") == true -> {
                    // Test our broadcast receiver by sending a test intent
                    val testIntent = Intent(scanAction)
                    testIntent.putExtra("com.symbol.datawedge.data_string", "TEST_BARCODE_12345")
                    testIntent.putExtra("com.symbol.datawedge.label_type", "TEST")
                    sendBroadcast(testIntent)
                    result.success("Test broadcast sent")
                    Log.d("DataWedge", "Test broadcast sent to check receiver")
                }
                else -> {
                    result.error("INVALID_ACTION", "Unknown DataWedge action", null)
                }
            }
        } catch (e: Exception) {
            result.error("DATAWEDGE_ERROR", e.message, null)
            Log.e("DataWedge", "Error handling DataWedge action: ${e.message}")
        }
    }
}
