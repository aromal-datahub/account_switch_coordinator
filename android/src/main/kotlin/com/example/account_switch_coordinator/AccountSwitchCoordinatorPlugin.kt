package com.example.account_switch_coordinator

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The app folder and local notifications, written without other packages. */
class AccountSwitchCoordinatorPlugin :
    FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activity: Activity? = null
    private val channelId = "account_switch_coordinator"

    private val manager: NotificationManager
        get() = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "account_switch_coordinator")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                // The same folder Flutter apps use for documents.
                "documentsDirectory" ->
                    result.success(context.getDir("flutter", Context.MODE_PRIVATE).absolutePath)
                "requestPermission" -> {
                    requestPermission()
                    result.success(null)
                }
                "show" -> {
                    show(
                        call.argument<Number>("id")!!.toInt(),
                        call.argument<String>("title")!!,
                        call.argument<String>("body")!!,
                    )
                    result.success(null)
                }
                "cancelAll" -> {
                    manager.cancelAll()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("failed", e.message, null)
        }
    }

    private fun requestPermission() {
        if (Build.VERSION.SDK_INT < 33) return
        val current = activity ?: return
        val permission = Manifest.permission.POST_NOTIFICATIONS
        if (current.checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
            current.requestPermissions(arrayOf(permission), 4101)
        }
    }

    private fun show(id: Int, title: String, body: String) {
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(channelId, "Saved notes", NotificationManager.IMPORTANCE_HIGH)
            )
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH)
        }
        context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            builder.setContentIntent(
                PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_IMMUTABLE)
            )
        }
        builder.setSmallIcon(context.applicationInfo.icon)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
        manager.notify(id, builder.build())
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onDetachedFromActivity() {
        activity = null
    }
}
