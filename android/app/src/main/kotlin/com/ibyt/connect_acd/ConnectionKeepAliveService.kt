package com.ibyt.connect_acd

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log

/**
 * Servico em primeiro plano que mantem a sessao Telnet viva enquanto o app
 * estiver em segundo plano: processo protegido, Wi-Fi ativo (WifiLock) e CPU
 * acordada (WakeLock parcial). Roda so enquanto houver sessao aberta.
 */
class ConnectionKeepAliveService : Service() {
    private var wifiLock: WifiManager.WifiLock? = null
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        criarCanal()
        val notificacao = montarNotificacao()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIFICATION_ID, notificacao, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notificacao)
        }
        adquirirTravas()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_NOT_STICKY

    override fun onTaskRemoved(rootIntent: Intent?) {
        // App removido dos recentes: a sessao morre junto, nao deixar travas orfas
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        liberarTravas()
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    private fun adquirirTravas() {
        try {
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            val modo = if (Build.VERSION.SDK_INT >= 29) {
                WifiManager.WIFI_MODE_FULL_LOW_LATENCY
            } else {
                WifiManager.WIFI_MODE_FULL_HIGH_PERF
            }
            wifiLock = wifi?.createWifiLock(modo, "connectacd:wifi")?.apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (e: Exception) {
            Log.w(TAG, "Nao foi possivel adquirir o WifiLock: $e")
        }
        try {
            val energia = getSystemService(Context.POWER_SERVICE) as? PowerManager
            wakeLock = energia?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "connectacd:sessao")?.apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (e: Exception) {
            Log.w(TAG, "Nao foi possivel adquirir o WakeLock: $e")
        }
    }

    private fun liberarTravas() {
        try {
            if (wifiLock?.isHeld == true) wifiLock?.release()
        } catch (e: Exception) {
            Log.w(TAG, "Erro ao liberar o WifiLock: $e")
        }
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (e: Exception) {
            Log.w(TAG, "Erro ao liberar o WakeLock: $e")
        }
        wifiLock = null
        wakeLock = null
    }

    private fun criarCanal() {
        if (Build.VERSION.SDK_INT >= 26) {
            val canal = NotificationChannel(
                CHANNEL_ID,
                "Sessão ativa",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Mantém a conexão com o servidor ativa em segundo plano"
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(canal)
        }
    }

    private fun montarNotificacao(): Notification {
        val abrir = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(this, 0, it, PendingIntent.FLAG_IMMUTABLE)
        }
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Sessão Protheus ativa")
            .setContentText("Toque para voltar ao app")
            .setOngoing(true)
            .setContentIntent(abrir)
            .build()
    }

    companion object {
        private const val TAG = "KeepAliveService"
        private const val CHANNEL_ID = "sessao_ativa"
        private const val NOTIFICATION_ID = 4101
    }
}
