package com.example.vwheel_mobile

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.max
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    companion object {
        private const val GAME_ROTATION_CHANNEL = "vwheel/game_rotation"
        private const val DEVICE_CHANNEL = "vwheel/device"
        private const val TARGET_SAMPLING_PERIOD_US = 5000 // 200 Hz
    }

    private var sensorManager: SensorManager? = null
    private var sensorListener: SensorEventListener? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, GAME_ROTATION_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    unregisterRotationListener()

                    val manager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
                    if (manager == null) {
                        events.error("UNAVAILABLE", "SensorManager unavailable", null)
                        return
                    }

                    val sensor = manager.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR)
                        ?: manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                    if (sensor == null) {
                        events.error("UNAVAILABLE", "No rotation vector sensor available", null)
                        return
                    }

                    val listener = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            val values = event.values
                            if (values.size < 3) return
                            val x = values[0].toDouble()
                            val y = values[1].toDouble()
                            val z = values[2].toDouble()
                            val w = if (values.size >= 4) {
                                values[3].toDouble()
                            } else {
                                sqrt(max(0.0, 1.0 - x * x - y * y - z * z))
                            }
                            events.success(doubleArrayOf(x, y, z, w))
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
                            // No-op
                        }
                    }

                    sensorManager = manager
                    sensorListener = listener

                    val registered = try {
                        manager.registerListener(listener, sensor, TARGET_SAMPLING_PERIOD_US)
                    } catch (_: SecurityException) {
                        manager.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_GAME)
                    }

                    if (!registered) {
                        unregisterRotationListener()
                        events.error("UNAVAILABLE", "Failed to register rotation sensor listener", null)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    unregisterRotationListener()
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setKeepScreenOn" -> {
                        val enabled = call.arguments as? Boolean ?: false
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun unregisterRotationListener() {
        val listener = sensorListener
        val manager = sensorManager
        if (listener != null && manager != null) {
            try {
                manager.unregisterListener(listener)
            } catch (_: Exception) {
                // Ignore cleanup exceptions
            }
        }
        sensorListener = null
        sensorManager = null
    }

    override fun onDestroy() {
        unregisterRotationListener()
        window?.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onDestroy()
    }
}
