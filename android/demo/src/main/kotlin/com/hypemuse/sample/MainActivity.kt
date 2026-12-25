package com.hypemuse.sample

import android.app.Activity
import android.os.Bundle
import com.hypemuse.device.BadgeActivity

class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        BadgeActivity.open(this, partner = "kotlin_demo")
        finish()
    }
}
