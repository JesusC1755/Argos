# Reglas de R8 para la compilación release (Flutter carga este archivo automáticamente).

# Métodos JNI de Mp3Encoder (libmp3lame_jni.so): R8 no debe renombrarlos.
-keepclasseswithmembernames class io.github.jesusc1755.argos.Mp3Encoder {
    native <methods>;
}
