-keep class org.mozilla.javascript.** { *; }
-keep class org.mozilla.classfile.ClassFileWriter
-dontwarn org.mozilla.javascript.tools.**

# Rhino contiene integraciones opcionales con APIs del JDK que Android no incluye.
-dontwarn org.mozilla.javascript.JavaToJSONConverters
-dontwarn javax.script.**
-dontwarn jdk.dynalink.**

# Protobuf Lite resuelve por nombre los campos de los mensajes generados del extractor.
-keepclassmembers class org.schabi.newpipe.extractor.** extends com.google.protobuf.GeneratedMessageLite {
    <fields>;
}
