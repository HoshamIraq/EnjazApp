# Keep ENJAZ native Android components, BroadcastReceiver, and MethodChannel handlers
-keep class com.enjaz.enjaz_app.** { *; }
-keepclassmembers class com.enjaz.enjaz_app.** { *; }

# Keep Flutter wrapper classes
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Optional Play Core deferred-components classes referenced by Flutter engine
-dontwarn com.google.android.play.core.**
