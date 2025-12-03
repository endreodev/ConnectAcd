package com.ibyt.connect_acd

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import android.widget.Toast
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.ibyt.connect_acd/scanner"
    private lateinit var methodChannel: MethodChannel
    private val DATAWEDGE_SCAN_ACTION = "com.ibyt.connect_acd.SCAN"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getDataWedgeVersion" -> {
                    getDataWedgeVersion(result)
                }
                "enableDataWedge" -> {
                    enableDataWedge(result)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        initializeScanner()
        createDatawedgeProfile()
    }

    override fun onResume() {
        super.onResume()
        registerScannerReceiver()
    }

    override fun onPause() {
        super.onPause()
        unregisterReceiver(datawedgeReceiver)
    }

    // --------------------------------------------------------------------
    // RECEBER O SCAN DO DATAWEDGE
    // --------------------------------------------------------------------
    private val datawedgeReceiver: BroadcastReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {

            if (intent == null) return

            when (intent.action) {

                DATAWEDGE_SCAN_ACTION, "com.symbol.datawedge.api.RESULT_ACTION" -> {
                    val barcode = extractBarcodeData(intent)
                    if (barcode.isNotEmpty()) {
                        sendScanToFlutter(barcode)
                    }
                }

                "com.symbol.datawedge.api.NOTIFICATION_ACTION" -> {
                    val txt = intent.getStringExtra("com.symbol.datawedge.api.NOTIFICATION_TEXT")
                    Toast.makeText(context, txt, Toast.LENGTH_SHORT).show()
                }
            }
        }
    }

    private fun registerScannerReceiver() {
        val filter = IntentFilter().apply {
            addAction(DATAWEDGE_SCAN_ACTION)
            addAction("com.symbol.datawedge.api.NOTIFICATION_ACTION")
            addAction("com.symbol.datawedge.api.RESULT_ACTION")
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(datawedgeReceiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            registerReceiver(datawedgeReceiver, filter)
        }
    }

    private fun extractBarcodeData(intent: Intent): String {

        return when {
            intent.hasExtra("com.symbol.datawedge.data_string") ->
                intent.getStringExtra("com.symbol.datawedge.data_string") ?: ""

            intent.hasExtra("com.symbol.datawedge.label_type") ->
                intent.getStringExtra("com.symbol.datawedge.label_type") ?: ""

            intent.hasExtra("com.symbol.datawedge.api.RESULT_TEXT") ->
                intent.getStringExtra("com.symbol.datawedge.api.RESULT_TEXT") ?: ""

            intent.hasExtra("com.symbol.datawedge.api.RESULT_LABEL_TYPE") ->
                intent.getStringExtra("com.symbol.datawedge.api.RESULT_LABEL_TYPE") ?: ""

            else -> ""
        }
    }

    private fun getDataWedgeVersion(result: MethodChannel.Result) {
        val i = Intent("com.symbol.datawedge.api.ACTION").apply {
            putExtra("com.symbol.datawedge.api.GET_VERSION_INFO", "")
        }
        try {
            sendBroadcast(i)
            // Since it's broadcast, we can't get direct result, but if no exception, assume available
            result.success("DataWedge Available")
        } catch (e: Exception) {
            result.error("UNAVAILABLE", "DataWedge not available", null)
        }
    }

    private fun enableDataWedge(result: MethodChannel.Result) {
        val i = Intent("com.symbol.datawedge.api.ACTION").apply {
            putExtra("com.symbol.datawedge.api.ENABLE_DATAWEDGE", true)
        }
        try {
            sendBroadcast(i)
            result.success(true)
        } catch (e: Exception) {
            result.error("ERROR", "Failed to enable DataWedge", null)
        }
    }

    private fun initializeScanner() {
        val i = Intent("com.symbol.datawedge.api.ACTION").apply {
            putExtra("com.symbol.datawedge.api.ENABLE_DATAWEDGE", true)
            putExtra("SEND_RESULT", "LAST_RESULT")
        }
        sendBroadcast(i)
    }

    // --------------------------------------------------------------------
    // CRIA PERFIL AUTOMATICAMENTE
    // --------------------------------------------------------------------
    private fun createDatawedgeProfile() {

        val mainProfile = Bundle().apply {
            putString("PROFILE_NAME", "ConnectAcdProfile")
            putString("PROFILE_ENABLED", "true")
            putString("CONFIG_MODE", "CREATE_IF_NOT_EXIST")
        }

        val appConfig = Bundle().apply {
            putString("PACKAGE_NAME", packageName)
            putStringArray("ACTIVITY_LIST", arrayOf("*"))
        }

        val intentConfig = Bundle().apply {
            putString("intent_output_enabled", "true")
            putString("intent_action", DATAWEDGE_SCAN_ACTION)
            putString("intent_delivery", "2") // broadcast
            putString("intent_category", "android.intent.category.DEFAULT")
        }

        val barcodeConfig = Bundle().apply {
            putString("decoder_ean13", "true")
            putString("decoder_code128", "true")
            putString("decoder_code39", "true")
            putString("decoder_upca", "true")
        }

        val pluginBarcode = Bundle().apply {
            putString("PLUGIN_NAME", "BARCODE")
            putString("RESET_CONFIG", "true")
            putBundle("PARAM_LIST", barcodeConfig)
        }

        val pluginIntent = Bundle().apply {
            putString("PLUGIN_NAME", "INTENT")
            putString("RESET_CONFIG", "true")
            putBundle("PARAM_LIST", intentConfig)
        }

        val config = Bundle().apply {
            putBundle("APP_LIST", appConfig)
            putParcelableArray("PLUGIN_CONFIG", arrayOf(pluginBarcode, pluginIntent))
        }

        mainProfile.putBundle("PLUGIN_CONFIG", config)

        val i = Intent("com.symbol.datawedge.api.ACTION").apply {
            putExtra("com.symbol.datawedge.api.SET_CONFIG", mainProfile)
        }

        sendBroadcast(i)
    }
}
