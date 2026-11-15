@echo off
rem ============================================================
rem  启动本仓库构建出来的 Paper 1.8.8 服务端
rem  1.8.8 只能用 Java 8 运行，换电脑请改下面这一行
rem ============================================================
set JAVA8=C:\Users\clsda\.jdks\jdk8u512-b09\bin\java.exe

cd /d "%~dp0.."
if not exist paperclip.jar (
    echo 找不到 paperclip.jar，请先运行: bash windows/build-all.sh
    pause
    exit /b 1
)
if not exist eula.txt (
    echo eula=true> eula.txt
    echo 已自动生成 eula.txt -^> 表示你同意 Minecraft EULA
)
"%JAVA8%" -Xms1G -Xmx2G -jar paperclip.jar nogui
pause
