package com.arsa.kyounime

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity()

override fun onCreate(savedInstanceState: Bundle?){
    super.onCreate(savedInstanceState)
    System.loadLibrary("librust_lib_kyounime")
    initTls(applicationContext)
}

private external fun initTls(ctx: android.content.Context)
