package com.careycarroll.fitnesstrainer.ios

import androidx.compose.ui.window.ComposeUIViewController
import com.careycarroll.fitnesstrainer.apple.AppleAppRoot
import com.careycarroll.fitnesstrainer.engine.EngineDefs
import platform.UIKit.UIViewController

fun MainViewController(defs: EngineDefs? = null): UIViewController = ComposeUIViewController {
    AppleAppRoot(initialDefs = defs)
}
