// android/build.gradle.kts (file a livello di progetto - Kotlin DSL)
buildscript {
    // Non usare 'ext.kotlin_version', definisci la versione direttamente o con val
    // val kotlin_version = "1.9.0" // Se vuoi definirla come variabile locale
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        // Sintassi Kotlin DSL per classpath
        classpath("com.android.tools.build:gradle:8.1.0") // O la tua versione di Gradle Plugin
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:1.9.0") // O la tua versione di Kotlin
        classpath("com.google.gms:google-services:4.4.2") // Usa l'ultima versione disponibile
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
