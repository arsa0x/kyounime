package com.arsa.kyounime

import android.content.Context
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    companion object {
        init {
            System.loadLibrary("librust_lib_kyounime")
        }
    }

    override fun onCreate(savedInstanceState: Bundle?){
        super.initTls(applicationContext)
        super.onCreate(savedInstanceState)
    }

    private external fun initTls(ctx: Context)
}
