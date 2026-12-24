package com.arsa.kyounime

import android.content.Context
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?){
        super.onCreate(savedInstanceState)
        initTls(applicationContext)
    }

    private external fun initTls(ctx: Context)

    companion object {
        init {
            System.loadLibrary("rust_lib_kyounime")
        }
    }
}
