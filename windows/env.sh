#!/usr/bin/env bash
# ============================================================
#  Paper 1.8.8 Windows 构建环境配置
#  换电脑后，通常只需要改下面两行路径。
# ============================================================

# JDK 8（必须是 8：1.8.8 的构建和运行都只认 Java 8）
PAPER_JAVA8="${PAPER_JAVA8:-/c/Users/clsda/.jdks/jdk8u512-b09}"

# Maven 安装目录（解压版即可，不需要配环境变量）
PAPER_MAVEN="${PAPER_MAVEN:-/c/Users/clsda/Tools/apache-maven-3.9.16}"

# 自检：找不到就报错，而不是让脚本跑到一半才失败
if [ ! -x "$PAPER_JAVA8/bin/java.exe" ] && [ ! -x "$PAPER_JAVA8/bin/java" ]; then
  echo "!! 找不到 JDK 8: $PAPER_JAVA8" >&2
  echo "   请修改 windows/env.sh 里的 PAPER_JAVA8" >&2
  exit 1
fi
if [ ! -f "$PAPER_MAVEN/bin/mvn.cmd" ]; then
  echo "!! 找不到 Maven: $PAPER_MAVEN" >&2
  echo "   请修改 windows/env.sh 里的 PAPER_MAVEN" >&2
  exit 1
fi
