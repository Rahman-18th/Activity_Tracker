import com.android.build.api.dsl.LibraryExtension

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

// Workaround AGP 9.0.x mismatch: SDK installs Platform 37 as "android-37.0"
// while plugins declaring compileSdk = 37 look up hash string "android-37".
subprojects {
    if (name == "flutter_local_notifications") {
        afterEvaluate {
            plugins.withId("com.android.library") {
                extensions.configure<LibraryExtension> {
                    compileSdk {
                        version = release(37) {
                            minorApiLevel = 0
                        }
                    }
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
