package com.example.collab_tasks

import android.app.*
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.*
import androidx.core.app.NotificationCompat

class CallBackgroundService : Service() {
    private var callWakeLock: PowerManager.WakeLock? = null
    private val wakeLockHandler = Handler(Looper.getMainLooper())
    private var callIsActive = false
    private val wakeLockRenewal = object : Runnable {
        override fun run() {
            if (!callIsActive) return
            val wakeLock = callWakeLock ?: return
            wakeLock.acquire(WAKE_LOCK_TIMEOUT_MILLIS)
            wakeLockHandler.postDelayed(this, WAKE_LOCK_RENEW_INTERVAL_MILLIS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        val powerManager = getSystemService(POWER_SERVICE) as? PowerManager
        callWakeLock = powerManager?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "$packageName:CallBackgroundService",
        )?.apply { setReferenceCounted(false) }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        createNotificationChannel()
        val displayName = intent?.getStringExtra(EXTRA_DISPLAY_NAME)
            ?.takeIf(String::isNotBlank)
            ?: applicationInfo.loadLabel(packageManager).toString()
        val notification = buildNotification(displayName)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_PHONE_CALL,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        startCallWakeLock()
        return START_NOT_STICKY
    }

    private fun startCallWakeLock() {
        val wakeLock = callWakeLock ?: return
        callIsActive = true
        wakeLockHandler.removeCallbacks(wakeLockRenewal)
        wakeLock.acquire(WAKE_LOCK_TIMEOUT_MILLIS)
        wakeLockHandler.postDelayed(wakeLockRenewal, WAKE_LOCK_RENEW_INTERVAL_MILLIS)
    }

    private fun releaseCallWakeLock() {
        callIsActive = false
        wakeLockHandler.removeCallbacks(wakeLockRenewal)
        callWakeLock?.let { wakeLock ->
            if (wakeLock.isHeld) wakeLock.release()
        }
        callWakeLock = null
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Removing the app task ends the call session. The Flutter activity is
        // already detached, so Dart cannot reliably release the Agora engine.
        stopForeground(STOP_FOREGROUND_REMOVE)
        releaseCallWakeLock()
        stopSelf()
        super.onTaskRemoved(rootIntent)

        // A stopped service does not guarantee immediate process death. End
        // this call-only process so native RTC capture cannot outlive the task.
        Process.killProcess(Process.myPid())
    }

    private fun createNotificationChannel() {
        val channel = NotificationChannel(
            CHANNEL_ID,
            ongoingCallText(),
            NotificationManager.IMPORTANCE_LOW,
        )
        getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
    }

    private fun buildNotification(displayName: String): Notification {
        val restoreIntent = PendingIntent.getActivity(
            this,
            NOTIFICATION_ID,
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val icon = applicationInfo.icon.takeIf { it != 0 } ?: android.R.drawable.sym_call_incoming
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(icon)
            .setContentTitle(displayName)
            .setContentText(ongoingCallText())
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setContentIntent(restoreIntent)
            .build()
    }

    private fun ongoingCallText(): String = when (WidgetLocalization.languageCode(applicationContext)) {
        "ru" -> "Звонок продолжается"
        "uk" -> "Дзвінок триває"
        else -> "Call in progress"
    }

    override fun onDestroy() {
        releaseCallWakeLock()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        const val EXTRA_DISPLAY_NAME = "com.example.collab_tasks.extra.CALL_DISPLAY_NAME"
        private const val CHANNEL_ID = "active_call_service"
        private const val NOTIFICATION_ID = 9417
        private const val WAKE_LOCK_TIMEOUT_MILLIS = 10 * 60 * 1000L
        private const val WAKE_LOCK_RENEW_INTERVAL_MILLIS = 5 * 60 * 1000L
    }
}
