# ProGuard/R8 rules for the release build.

# --- google_mlkit_text_recognition ---
# Only the Latin text-recognition model is bundled with the app. The plugin
# still references the other language recognizers, which makes R8 fail with
# "Missing classes" during minifyReleaseWithR8. Silence those references and
# keep the ML Kit classes that are loaded reflectively.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
-keep class com.google.mlkit.vision.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }

# --- Flutter deferred components (Play Core) ---
# The Flutter engine references Play Core split-install classes even when
# deferred components are not used.
-dontwarn com.google.android.play.core.**

# --- Firebase / Google Sign-In ---
# Keep annotated model/serialization classes used via reflection.
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes InnerClasses,EnclosingMethod
-keepclassmembers class * {
    @com.google.firebase.firestore.PropertyName <methods>;
}

# --- Credential Manager (google_sign_in 7.x) ---
# google_sign_in now authenticates through androidx.credentials, which loads its
# Play Services provider reflectively. The rules shipped with
# credentials-play-services-auth only keep CredentialProviderPlayServicesImpl,
# not the controllers it dispatches to.
# https://developer.android.com/identity/sign-in/credential-manager
-if class androidx.credentials.CredentialManager
-keep class androidx.credentials.playservices.** {
    *;
}

# --- flutter_local_notifications ---
# The plugin persists notification/isolate state with Gson, which matches on
# field names — renaming them silently breaks tap handling and rescheduling.
# Required by the plugin's own README when minification is on.
-keep class com.dexterous.** { *; }

# Gson reflects over generic types; without these the type tokens erase.
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keepclassmembers,allowobfuscation class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-dontwarn sun.misc.**
