-keepattributes *Annotation*
-keepclassmembers class * {
    @kotlinx.serialization.Serializable <methods>;
}
-keep,includedescriptorclasses class com.careycarroll.fitnesstrainer.**$$serializer { *; }
-keepclassmembers class com.careycarroll.fitnesstrainer.** {
    *** Companion;
}
