#!/bin/bash
# 完整重建：原版 jar -> 反编译 -> 打补丁 -> 编译 -> 打包 paperclip.jar
# 任何一步失败都会立刻停下（旧版本用 && 串联，但 paperclip.sh 自己不会退出非零，
# 于是最后一句 "Build success!" 会骗人）。
set -euo pipefail

# 无论在哪个目录调用，都切到仓库根目录再跑（remap.sh 等脚本以 pwd 为准）
cd "$(cd "$(dirname "$0")" && pwd -P)"

git submodule update --init
./remap.sh
./decompile.sh
./init.sh
./newApplyPatches.sh
mvn clean install
./paperclip.sh "$(pwd)"
