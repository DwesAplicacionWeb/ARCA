allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// Fuerza compileSdk >= 35 en plugins antiguos (p. ej. flutter_compass_v2 con compileSdk 33).
gradle.afterProject {
    if (plugins.hasPlugin("com.android.library")) {
        val androidExt = extensions.findByName("android")
        if (androidExt != null) {
            try {
                val getCompileSdk = androidExt.javaClass.getMethod("getCompileSdk")
                val setCompileSdk =
                    androidExt.javaClass.getMethod("setCompileSdk", Integer::class.java)
                val current = (getCompileSdk.invoke(androidExt) as? Int) ?: 0
                if (current in 1..34) {
                    setCompileSdk.invoke(androidExt, 35)
                }
            } catch (_: Exception) {
                try {
                    val m = androidExt.javaClass.getMethod(
                        "compileSdkVersion",
                        Int::class.javaPrimitiveType
                    )
                    m.invoke(androidExt, 35)
                } catch (_: Exception) {
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
