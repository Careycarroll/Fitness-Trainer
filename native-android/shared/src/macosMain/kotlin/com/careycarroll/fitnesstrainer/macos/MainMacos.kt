package com.careycarroll.fitnesstrainer.macos

import androidx.compose.ui.window.Window
import com.careycarroll.fitnesstrainer.apple.AppleAppRoot
import platform.AppKit.NSApplication
import platform.AppKit.NSApplicationActivationPolicy

fun main() {
    val app = NSApplication.sharedApplication()
    app.setActivationPolicy(NSApplicationActivationPolicy.NSApplicationActivationPolicyRegular)
    Window("Fitness-Trainer") {
        AppleAppRoot()
    }
    app.run()
}
