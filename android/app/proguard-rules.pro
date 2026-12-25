# Mantener intactas las clases y campos nativos JNI de libkiwix / libzim / ReLinker.
-keep class org.kiwix.libzim.** { *; }
-keep class org.kiwix.libkiwix.** { *; }
-keep class com.getkeepsafe.relinker.** { *; }
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}
