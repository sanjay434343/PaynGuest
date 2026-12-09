package com.sanjay.paynguest

import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.paynguest/litert_ai"
    private val executor = Executors.newSingleThreadExecutor()

    private var loadedModelPath: String? = null
    private var engine: Engine? = null
    private var conversation: Conversation? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getModelPath" -> {
                        val dir = File(filesDir, "models")
                        if (!dir.exists()) dir.mkdirs()
                        result.success(
                            File(dir, "LFM2.5-230M_int4_v0200.litertlm").absolutePath
                        )
                    }
                    "initModel" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank() || !File(path).exists()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        executor.execute {
                            try {
                                if (engine != null && loadedModelPath == path) {
                                    runOnUiThread { result.success(true) }
                                    return@execute
                                }
                                closeLiteRt()
                                val config = EngineConfig(
                                    modelPath = path,
                                    backend = Backend.CPU(),
                                    cacheDir = cacheDir.absolutePath
                                )
                                val newEngine = Engine(config).apply { initialize() }
                                engine = newEngine
                                conversation = newEngine.createConversation()
                                loadedModelPath = path
                                runOnUiThread { result.success(true) }
                            } catch (e: Exception) {
                                closeLiteRt()
                                runOnUiThread { result.success(false) }
                            }
                        }
                    }
                    "generate" -> {
                        val prompt = call.argument<String>("prompt") ?: ""
                        if (prompt.isBlank()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        executor.execute {
                            val activeConversation = conversation
                            if (activeConversation == null) {
                                runOnUiThread { result.success(null) }
                                return@execute
                            }
                            try {
                                val reply = activeConversation.sendMessage(prompt).toString()
                                runOnUiThread { result.success(reply) }
                            } catch (e: Exception) {
                                runOnUiThread { result.success(null) }
                            }
                        }
                    }
                    "resetChat" -> {
                        executor.execute {
                            try {
                                conversation?.close()
                                conversation = engine?.createConversation()
                                runOnUiThread { result.success(true) }
                            } catch (e: Exception) {
                                runOnUiThread { result.success(false) }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun closeLiteRt() {
        try {
            conversation?.close()
        } catch (_: Exception) {
        }
        conversation = null
        try {
            engine?.close()
        } catch (_: Exception) {
        }
        engine = null
        loadedModelPath = null
    }

    override fun onDestroy() {
        executor.execute { closeLiteRt() }
        executor.shutdown()
        super.onDestroy()
    }
}
