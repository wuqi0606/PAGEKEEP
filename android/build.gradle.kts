allprojects {
    repositories {
        // 本机访问 dl.google.com 的 maven2 路径会超时（Connection timed out），
        // 因此把公开镜像放在前面；这些仓库的坐标与 google()/mavenCentral() 完全一致，
        // 换到网络正常的 CI 上同样可用。
        maven(url = "https://maven.aliyun.com/repository/google")
        maven(url = "https://maven.aliyun.com/repository/public")
        // Flutter 引擎工件（io.flutter:*）的官方托管地址。
        maven(url = "https://storage.googleapis.com/download.flutter.io")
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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
