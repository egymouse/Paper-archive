#!/usr/bin/env bash
# ============================================================
#  把 PaperSpigot-Server 的 shaded jar 和原版 server jar
#  合并成可单文件运行的 paperclip.jar
#
#  用法：./paperclip.sh [仓库根目录]
#
#  不带参数时默认取本脚本所在目录。旧版本是 basedir="$(cd "$1" && pwd -P)"，
#  忘了传参数就会得到空的 basedir，Maven 收到
#  -Dvanillajar=/Paperclip/minecraft_server.1.8.8.jar 这种不存在的路径，
#  插件报 "vanillaMinecraft jar does not exist!"（而且脚本仍然打印 Build success）。
# ============================================================
set -euo pipefail

PS1="$"

scriptdir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
basedir="${1:-$scriptdir}"
if [ ! -d "$basedir" ]; then
    echo "!! 仓库根目录不存在: $basedir" >&2
    exit 1
fi
basedir="$(cd "$basedir" && pwd -P)"
cd "$basedir"

paperjar="$basedir/Paperclip/paperspigot-1.8.8.jar"
vanillajar="$basedir/Paperclip/minecraft_server.1.8.8.jar"

# Maven 是 Windows 程序，看不懂 MSYS 的 /c/... 路径（会被解析成 C:\c\...）。
# windows/mvn 包装器会做这个转换；这里再做一次，直接调系统 mvn 也不会挂。
winpath() {
    if command -v cygpath >/dev/null 2>&1; then
        cygpath -w "$1"
    else
        printf '%s\n' "$1"
    fi
}

echo "==> 复制 jar 到 Paperclip/"
cp ./PaperSpigot-Server/target/paperspigot*-SNAPSHOT.jar "$paperjar"
cp ./work/1.8.8/1.8.8.jar "$vanillajar"

for f in "$paperjar" "$vanillajar"; do
    if [ ! -f "$f" ]; then
        echo "!! 打包所需的 jar 不存在: $f" >&2
        exit 1
    fi
done

echo "    paperjar   = $paperjar"
echo "    vanillajar = $vanillajar"

echo "==> 打包 paperclip.jar"
cd "$basedir/Paperclip"
mvn clean package -Dmcver=1.8.8 \
    "-Dpaperjar=$(winpath "$paperjar")" \
    "-Dvanillajar=$(winpath "$vanillajar")"

cd "$basedir"
finaljar="$(ls ./Paperclip/assembly/target/paperclip-*.jar 2>/dev/null | head -n 1 || true)"
if [ -z "$finaljar" ]; then
    echo "!! 没有生成 Paperclip/assembly/target/paperclip-*.jar，往上翻日志找 ERROR" >&2
    exit 1
fi

rm -f ./paperclip.jar
cp "$finaljar" ./paperclip.jar

echo ""
echo "Build success!"
echo "Copied final jar to $(pwd)/paperclip.jar"
