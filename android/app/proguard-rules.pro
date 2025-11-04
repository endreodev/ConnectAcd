# Add project specific ProGuard rules here.
# You can control the set of applied configuration files using the
# proguardFiles setting in build.gradle.
#
# For more details, see
#   http://developer.android.com/guide/developing/tools/proguard.html

# Flutter specific rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }
-dontwarn io.flutter.embedding.**

# Prevent obfuscation of injected field names in Dart objects
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
-keepattributes EnclosingMethod
-keepattributes SourceFile
-keepattributes LineNumberTable

# Keep the names of classes/members we need for reflection.
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# For DataWedge plugin - More specific rules
-keep class com.symbol.** { *; }
-keep class com.symbol.datawedge.** { *; }
-dontwarn com.symbol.**

# Keep application class and MainActivity
-keep class com.ibyt.connect_baggio.** { *; }
-keep class com.ibyt.connect_baggio.MainActivity { *; }

# For permission handler
-keep class com.baseflow.permissionhandler.** { *; }

# For sqflite
-keep class io.flutter.plugins.sqflite.** { *; }

# For shared preferences
-keep class io.flutter.plugins.sharedpreferences.** { *; }

# General Android rules
-keep class android.support.** { *; }
-keep class androidx.** { *; }
-dontwarn android.support.**
-dontwarn androidx.**

# Keep native method names
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep enum classes
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Keep parcelable classes
-keep class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator CREATOR;
}

# Optimization settings for better R8 performance
-optimizations !code/simplification/arithmetic,!code/simplification/cast,!field/*,!class/merging/*
-optimizationpasses 5
-allowaccessmodification
-dontpreverify

# Keep crash reporting information
-keepattributes SourceFile,LineNumberTable
-keep public class * extends java.lang.Exception

# Don't warn about missing classes that are not used
-dontwarn java.lang.instrument.ClassFileTransformer
-dontwarn sun.misc.SignalHandler