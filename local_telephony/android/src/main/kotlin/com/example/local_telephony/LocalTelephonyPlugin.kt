package com.example.local_telephony

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.telecom.TelecomManager
import android.telephony.SmsManager
import android.telephony.TelephonyManager
import android.os.Build
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

object CallStateTracker {
    var isOffhook = false
}

class LocalTelephonyPlugin: FlutterPlugin, MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var phoneCallReceiver: PhoneCallReceiver? = null

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "local_telephony")
        channel.setMethodCallHandler(this)
        context = flutterPluginBinding.applicationContext

        // Register the dynamic broadcast receiver for phone state changes
        phoneCallReceiver = PhoneCallReceiver(channel)
        val filter = IntentFilter(TelephonyManager.ACTION_PHONE_STATE_CHANGED)
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(phoneCallReceiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            context.registerReceiver(phoneCallReceiver, filter)
        }
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "silenceCall" -> {
                try {
                    val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                    result.success(true)
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }
            "rejectCall" -> {
                try {
                    // Check if user is ALREADY on an active call
                    if (CallStateTracker.isOffhook) {
                        // Ending the call now might drop the active call (Motorola bug/Call Waiting)
                        // Instead, we just silence it.
                        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                        result.success(false)
                        return
                    }

                    val telecomManager = context.getSystemService(Context.TELECOM_SERVICE) as TelecomManager
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        if (context.checkSelfPermission(android.Manifest.permission.ANSWER_PHONE_CALLS) == android.content.pm.PackageManager.PERMISSION_GRANTED) {
                            @Suppress("DEPRECATION")
                            telecomManager.endCall()
                            result.success(true)
                        } else {
                            result.error("PERMISSION_DENIED", "ANSWER_PHONE_CALLS permission not granted", null)
                        }
                    } else {
                        // On older versions we silence since direct reject is harder without reflection
                        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                        result.success(false)
                    }
                } catch (e: Exception) {
                    result.error("ERROR", e.message, null)
                }
            }
            "sendSMS" -> {
                val phoneNumber = call.argument<String>("phoneNumber")
                val message = call.argument<String>("message")
                if (phoneNumber != null && message != null) {
                    try {
                        val smsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            context.getSystemService(SmsManager::class.java)
                        } else {
                            @Suppress("DEPRECATION")
                            SmsManager.getDefault()
                        }
                        smsManager.sendTextMessage(phoneNumber, null, message, null, null)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                } else {
                    result.error("INVALID_ARGUMENTS", "PhoneNumber or message is null", null)
                }
            }
            else -> {
                result.notImplemented()
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        if (phoneCallReceiver != null) {
            try {
                context.unregisterReceiver(phoneCallReceiver)
            } catch (e: Exception) {
                Log.e("LocalTelephonyPlugin", "Error unregistering receiver", e)
            }
            phoneCallReceiver = null
        }
    }
}

class PhoneCallReceiver(private val channel: MethodChannel) : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == TelephonyManager.ACTION_PHONE_STATE_CHANGED) {
            val state = intent.getStringExtra(TelephonyManager.EXTRA_STATE)
            val number = intent.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER)
            
            Log.d("PhoneCallReceiver", "State: $state, Number: $number")
            
            if (state == TelephonyManager.EXTRA_STATE_OFFHOOK) {
                CallStateTracker.isOffhook = true
            } else if (state == TelephonyManager.EXTRA_STATE_IDLE) {
                CallStateTracker.isOffhook = false
            }
            
            if (state == TelephonyManager.EXTRA_STATE_RINGING) {
                channel.invokeMethod("onCallIncoming", mapOf("number" to number))
            }
        }
    }
}
