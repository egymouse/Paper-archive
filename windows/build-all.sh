#!/usr/bin/env bash
# ============================================================
#  一键重建 Paper 1.8.8 开发环境（Windows / Git Bash）
#
#  在仓库根目录执行：
#      bash windows/build-all.sh
#
#  它做的正是 README 里 ./build.sh 的那 7 步，但：
#   - 每步都检查返回值，出错立刻停（build.sh 不会停）
#   - 自动使用 JDK 8 + 路径转换过的 mvn
#   - 强制 LF 换行，避免补丁文件被 Windows 改成 CRLF
#
#  已经生成过的东西（work/ 反编译缓存、各个 *-Spigot 目录）会自动跳过/复用。
#  想从头再来：删掉 work/ 和 Spigot-*、PaperSpigot-* 目录后重跑。
# ============================================================
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
. "$ROOT/windows/env.sh"

export PATH="$ROOT/windows:$PAPER_JAVA8/bin:$PATH"
export MAVEN_OPTS="${MAVEN_OPTS:--Xmx2g}"
# 让本脚本里所有 git 命令（含 git clone / git am）都用 LF
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.autocrlf GIT_CONFIG_VALUE_0=false

step() { echo; echo "=============================================================="; echo "== $*"; echo "=============================================================="; }

step "0. 检查"
git rev-parse --git-dir >/dev/null
[ -f 1.8.8.jar ] || { echo "!! 根目录缺少 1.8.8.jar（原版服务端），无法继续"; exit 1; }
echo "JDK8  : $PAPER_JAVA8"
echo "Maven : $PAPER_MAVEN"
echo "仓库  : $ROOT"

step "1. 子模块：Bukkit / CraftBukkit / BuildData / Paperclip"
git config core.autocrlf false
git submodule update --init
# 子模块也设成 LF（只影响工作区，不改历史）
for d in BuildData Bukkit CraftBukkit Paperclip; do
  [ -d "$d" ] && git -C "$d" config core.autocrlf false && git -C "$d" checkout-index -a -f >/dev/null 2>&1 || true
done

step "2. remap.sh：原版 jar 的混淆名 -> 可读名（net.minecraft.server.*）"
./remap.sh

step "3. decompile.sh：反编译 NMS 成 .java"
./decompile.sh

step "4. init.sh：把 CraftBukkit/nms-patches 打到反编译源码上（生成 patched 分支）"
./init.sh

step "5. newApplyPatches.sh：四层补丁全部 git am 上去"
./newApplyPatches.sh

step "6. mvn clean install：编译 PaperSpigot-API + PaperSpigot-Server"
mvn -B clean install

step "7. paperclip.sh：把服务端和原版 jar 打包成 paperclip.jar"
# 注意：paperclip.sh 的第一个参数必须是仓库根目录的绝对路径。
# README 里写的 `./paperclip.sh` 其实会拿到空参数（"cd: null directory"），
# 结果 Maven 收不到 -Dpaperjar / -Dvanillajar，报 "vanillaMinecraft jar does not exist"。
# 另外它无论如何都会打印 "Build success!"，所以这里单独检查产物。
rm -f "$ROOT/paperclip.jar"
./paperclip.sh "$ROOT"
[ -f "$ROOT/paperclip.jar" ] || { echo "!! paperclip.jar 没有生成，往上翻日志找 ERROR"; exit 1; }

step "完成"
echo "产物：$ROOT/paperclip.jar"
echo "可编辑源码："
echo "  服务端  $ROOT/PaperSpigot-Server/src/main/java"
echo "  API     $ROOT/PaperSpigot-API/src/main/java"
