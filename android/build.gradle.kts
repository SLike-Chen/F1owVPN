allprojects {
    repositories {
        maven { url = uri("https://repo.huaweicloud.com/repository/maven/") }
        maven { url = uri("https://maven.aliyun.com/repository/public") }
        maven { url = uri("https://jitpack.io") }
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

// Some plugins still declare compileSdk 35. Only platform 34/36 is installed
// here, and the app itself targets 36, so compile every Android subproject
// against 36 instead of patching the pub cache after each `pub get`.
fun Project.forceCompileSdk36() {
    val androidExt = extensions.findByName("android") ?: return
    val cls = androidExt.javaClass
    runCatching {
        cls.getMethod("compileSdkVersion", Integer.TYPE).invoke(androidExt, 36)
    }.recoverCatching {
        cls.getMethod("setCompileSdkVersion", Integer.TYPE).invoke(androidExt, 36)
    }
}

subprojects {
    if (state.executed) {
        forceCompileSdk36()
    } else {
        afterEvaluate { forceCompileSdk36() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
