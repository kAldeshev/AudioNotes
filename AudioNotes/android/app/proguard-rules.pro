# Flutter-specific ProGuard rules
# Keep Flutter wrapper classes
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep speech_to_text
-keep class com.csdcorp.speech_to_text.** { *; }

# Keep sqflite
-keep class com.tekartik.sqflite.** { *; }
