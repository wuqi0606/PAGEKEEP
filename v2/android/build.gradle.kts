allprojects {
    repositories {
        // 本机 dl.google.com 超时（见仓库 app/README.md 构建环境适配）；
        // 镜像坐标与官方一致，CI 上同样可用。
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
