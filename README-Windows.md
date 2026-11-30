# Paper 1.8.8（Paper-archive / `ver/1.8.8`）Windows 开发环境 · 从零到能改代码

> 这份文档是"说明书 + 教程"：既记录这台电脑上已经搭好的环境，也解释每一步**为什么**要那么做，
> 以及以后换电脑时你自己怎么复现（不需要再问人）。

---

## 0. 三条命令速览

| 我想…… | 做什么 |
|---|---|
| 改代码 | 在 `PaperSpigot-Server\src\main\java` 或 `PaperSpigot-API\src\main\java` 里改 |
| 重新编译 / 打包 | 在仓库根目录执行 `bash windows/build-all.sh` |
| 启动服务器 | 双击 `windows\run-server.cmd` |
| 把改动变成"补丁"提交上去 | 在根目录 `./rebuildPatches.sh`，然后再提交根仓库 |

---

## 0.5 本机已验证（2026-11-15，不是"应该能行"，是"真跑过"）

| 项目 | 结果 |
|---|---|
| 全量构建 `mvn clean install` | **BUILD SUCCESS**，5 分 02 秒，5358 个测试全绿 |
| 增量重编（改 1 个文件） | 12.6 秒 |
| 打包 | `paperclip.jar` 19.6 MB |
| 真的启动 | `Done (5.004s)!`，日志里 `This server is running CraftBukkit version git-PaperSpigot-8a4184b (MC: 1.8.8)` ← 8a4184b 就是你最后一个提交 |
| 你的补丁真的在最终 jar 里 | `net/minecraft/server/v1_8_R3/PacketPlayOutExhaustion.class` |

> 运行时小技巧：paperclip 第一次启动会去 `launcher.mojang.com` 下载原版 jar，
> 缓存在 `cache\mojang_1.8.8.jar`。如果哪天这个地址也失效了，
> 把仓库里的 `1.8.8.jar` 复制成 `cache\mojang_1.8.8.jar` 就能离线跑（两者 md5 一致）。

---

## 1. 目录地图：哪个是源码，哪个是生成物

```
Paper-archive\                     ← 你的 fork（git 仓库）。只有这里值得 git push
├─ 1.8.8.jar                       ← 原版 1.8.8 服务端（Mojang 官方下载链接早已失效，
│                                     你把这个文件提交进仓库了，很关键，别删）
├─ pom.xml                         ← Maven 父 POM（只包含下面两个模块）
│
├─ Bukkit\           ┐
├─ CraftBukkit\      │ 4 个 git 子模块（submodule）= 干净的"上游基线"
├─ BuildData\        │  Bukkit/CraftBukkit/BuildData 来自 hub.spigotmc.org，
├─ Paperclip\        ┘  Paperclip 来自 GitHub
│
├─ Bukkit-Patches\           29 个补丁  → 打到 Bukkit 上，得到 Spigot-API
├─ CraftBukkit-Patches\     160 个补丁  → 打到 CraftBukkit 上，得到 Spigot-Server
├─ Spigot-API-Patches\       23 个补丁  → 打到 Spigot-API 上，得到 PaperSpigot-API
├─ Spigot-Server-Patches\   104 个补丁  → 打到 Spigot-Server 上，得到 PaperSpigot-Server
│                                        （最后两个就是你的 0103 / 0104）
│
├─ Spigot-API\        ┐  中间产物，脚本生成，已被 .gitignore 忽略
├─ Spigot-Server\     │  可以随时删掉重建
├─ PaperSpigot-API\   │  ← ★ 真正给你改代码的地方（API 侧）
├─ PaperSpigot-Server\┘  ← ★ 真正给你改代码的地方（服务端侧）
│
├─ work\1.8.8\                反编译缓存（原版 jar → 可读 NMS 源码），可删
├─ paperclip.jar              最终产物（能直接 java -jar 跑的服务端）
└─ windows\                   我给你加的 Windows 辅助脚本（env.sh / mvn / build-all.sh / run-server.cmd）
```

**一句话记法**：`*-Patches` 是"补丁"（要提交进 git 的东西），
`Spigot-*` / `PaperSpigot-*` 是"补丁打出来的结果"（随时可丢弃重建）。

---

## 2. 这个项目的"补丁套娃"到底是怎么回事

Paper 1.8.8 太老了，那时还没有后来那套 Gradle/paperweight 工具，
也没有把 Minecraft 源码公开分发，所以它的做法是**四层 git 补丁**：

```
原版 1.8.8.jar（混淆，类名是 a、b、c…）
   │  ① remap.sh       用 BuildData\mappings 把混淆名换成可读名
   ▼                     （net.minecraft.server.Entity、World 这种）
可读名 jar
   │  ② decompile.sh   用 fernflower 反编译成 .java（1084 个类）
   ▼
work\1.8.8\net\minecraft\server\*.java
   │  ③ init.sh        把 CraftBukkit\nms-patches（160 个）打到这些源码上
   ▼                     → 得到 CraftBukkit 的 "patched" 分支
CraftBukkit（带 Spigot 的 NMS 修改）
   │  ④ newApplyPatches.sh：把 4 套补丁分别 git am 上去
   ▼
Spigot-API      = Bukkit       + Bukkit-Patches
Spigot-Server   = CraftBukkit(patched) + CraftBukkit-Patches
PaperSpigot-API = Spigot-API   + Spigot-API-Patches
PaperSpigot-Server = Spigot-Server + Spigot-Server-Patches    ← 你的改动在这里
   │  ⑤ mvn clean install   编译；shade 插件把包名重定位成 net.minecraft.server.v1_8_R3
   ▼
PaperSpigot-Server\target\paperspigot-1.8.8-R0.1-SNAPSHOT.jar
   │  ⑥ paperclip.sh        和原版 jar 合并成单文件启动器
   ▼
paperclip.jar  ← 最终能跑的服务端
```

### 关键概念：**一个 commit = 一个补丁**

- 每个 `*-Patches\NNNN-xxx.patch` 就是一个 git commit 的导出文件（`git format-patch` 产物，
  长得像一封邮件：`From / Date / Subject / diff`）。
- `git am`（apply mailbox）就是"读这个文件，把里面的提交重新创建出来"。
- 所以 `PaperSpigot-Server` 目录里 `git status` 显示 *ahead 104 commits*，
  意思就是"这里有 104 个补丁"；`git log` 看到的就是补丁列表，提交信息就是补丁标题。
- 每个派生目录里有两个名字很像的东西：
  - `upstream`（remote）= 指向上一层目录（例如 `PaperSpigot-Server` 的 upstream 是 `..\Spigot-Server`）
  - `upstream/upstream`（远端分支）= "基线提交"，也就是**打补丁之前**的状态
- 这也是为什么补丁脚本第一步总是 `git reset --hard upstream/upstream`：
  **先回到干净的基线，再把补丁一条条重放**。所以那个目录里**没提交的改动会被直接丢掉**。

---

## 3. 日常开发流程（最常用，建议背下来）

### 3.1 改代码

直接在 IDE 里改 `PaperSpigot-Server\src\main\java\...`（服务端逻辑，NMS/Bukkit 实现）
或 `PaperSpigot-API\src\main\java\...`（给插件用的 API 接口）。

### 3.2 编译验证

```bash
cd C:\Users\clsda\IdeaProjects\Paper-archive

# 日常：只重编服务端模块（实测改一个文件后 ~13 秒）
mvn -o -B -pl PaperSpigot-Server install -DskipTests

# 第一次 / API 也改过：把 API 一起编
mvn -o -B -pl PaperSpigot-Server -am install -DskipTests

# 全量（含 5358 个测试，实测 ~5 分钟）
mvn -B clean install

# 打包成能跑的单文件服务端（~1 分钟）
./paperclip.sh               # 参数可省略（默认取脚本所在目录）；带 "$(pwd)" 也行
```
> Windows 下建议直接用 `windows\mvn`（或已加进 PATH 的那份）——它会自动切到 JDK 8，
> 并把 `/c/...` 路径转成 `C:\...`。直接敲系统 `mvn` 会用 JDK 25，编译必失败。

### 3.3 把改动"变成补丁"（这是 Paper 的核心操作）

改完代码后，改动现在只是 `PaperSpigot-Server\` 里**未提交**的文件修改。
Paper 的规矩是：**一个补丁 = 一个 commit = 一个 .patch 文件**。所以要：

```bash
cd C:\Users\clsda\IdeaProjects\Paper-archive\PaperSpigot-Server
git status                 # 看看改了哪些文件
git add -A
git commit -m "Exhaustion Packet: 增加饥饿度同步"   # 提交信息 = 补丁标题

cd ..                      # 回到根目录
./rebuildPatches.sh        # 把 104 个 commit 重新导出成 Spigot-Server-Patches\*.patch
git status                 # 会看到 Spigot-Server-Patches\ 里多了 0105-xxx.patch
git add -A
git commit -m "Add exhaustion sync patch"
git push origin ver/1.8.8  # 推到你的 GitHub fork
```

### 3.4 修改**已有**补丁

不要新建一个补丁去"修"老补丁，Paper 的做法是直接改历史那一条：

```bash
cd PaperSpigot-Server
git rebase -i upstream/upstream    # 打开编辑器
#   把要改的那一行的 pick 改成 edit，保存退出
#   然后改代码、git add -A、git commit --amend
git rebase --continue
cd .. && ./rebuildPatches.sh
```
（`pick`=保留，`edit`=停下来让我改，`reword`=只改提交信息，`squash`=合并进上一条）

### 3.5 绝对不要做的事

| 别做 | 后果 |
|---|---|
| 在 `PaperSpigot-Server` 改完代码**不提交**，就跑 `applyPatches` / `build-all.sh` | `git reset --hard` 把改动全部清掉，找不回来 |
| 直接改 `Spigot-API` / `Spigot-Server`（中间层） | `rebuildPatches.sh` 里那两行是注释掉的，你的改动不会被导出成补丁 |
| 用 JDK 21/25 编译 | 1.8.8 的源码/插件链只认 Java 8 |
| 用 `git push -f` | 会覆盖远端历史 |

---

## 4. Git 命令手册（按场景，不讲废话）

### 4.1 先理解 4 个概念

| 概念 | 通俗解释 | 本项目里的样子 |
|---|---|---|
| 工作区 | 硬盘上你现在看到的文件 | `PaperSpigot-Server\src\...\FoodMetaData.java` |
| 暂存区（index） | `git add` 之后、"拍照"之前的地方 | — |
| 提交（commit） | 一次快照，带信息和 sha（如 `8a4184b`） | 一个补丁 |
| 分支（branch） | 指向某个提交的"便利贴"，会跟着新提交往前走 | `ver/1.8.8` |

### 4.2 看：先搞清楚自己在哪

| 命令 | 作用 |
|---|---|
| `git status` | 当前分支、改了哪些文件、领先/落后远端多少（最常用） |
| `git log --oneline -20` | 最近 20 个提交（一行一个） |
| `git log --oneline --graph --all` | 带分支图 |
| `git branch -vv` | 本地分支列表 + 各自跟踪的远端分支 + 最新提交 |
| `git branch -a` | 连远端分支一起看（`remotes/origin/ver/1.8.8` 这种） |
| `git remote -v` | 远端仓库地址（`origin` = 你的 fork，`upstream` = 上一层目录） |
| `git diff` | 工作区 vs 暂存区的差异 |
| `git diff --stat` | 只看"改了几个文件、几行" |
| `git show <sha>` | 看某次提交改了什么 |
| `git rev-list --count upstream/upstream..HEAD` | 数"我比基线多几个提交"= 有几个补丁 |

### 4.3 拿代码 / 同步

| 命令 | 作用 |
|---|---|
| `git clone --branch ver/1.8.8 --single-branch <url> <目录>` | 只拉 1.8.8 这一个分支（快，几百 MB 而不是几 GB） |
| `git submodule update --init` | 把 4 个子模块按"锁定版本"拉下来（`-838b405 BuildData` 前面的 `-` 表示还没初始化） |
| `git submodule status` | 看子模块当前锁定在哪个提交 |
| `git fetch origin` | 只下载远端更新，**不**动你的文件 |
| `git pull` | = `git fetch` + `git merge`（把远端改动合并进来） |
| `git push origin ver/1.8.8` | 把本地提交推到你的 fork |

### 4.4 提交

| 命令 | 作用 |
|---|---|
| `git add -A` | 把所有改动放进暂存区（包括新增/删除） |
| `git add <文件>` | 只加指定文件 |
| `git commit -m "标题"` | 生成提交 |
| `git commit --amend` | 修改**最后一次**提交（改内容或改提交信息） |
| `git stash` / `git stash pop` | 把未提交改动先"收起来" / 再拿回来（换分支前救急） |

### 4.5 补丁专用（Paper 的命脉）

| 命令 | 作用 |
|---|---|
| `git am --3way 目录/*.patch` | 把一堆 .patch 依次变回提交（= 打补丁）。`--3way` 让冲突时能做三方合并 |
| `git am --abort` | 打补丁失败了，回到打之前的状态 |
| `git format-patch -N -o 目录 upstream/upstream` | 把 `upstream/upstream` 之后的每个提交导出成 .patch（= 保存补丁） |
| `git rebase -i upstream/upstream` | 交互式重写这些补丁（改、删、合并、调顺序） |
| `git rebase --continue` / `--abort` | 继续 / 放弃 |
| `git reset --hard upstream/upstream` | **危险**：丢弃所有改动，回到基线。补丁脚本内部就是这么干的 |

### 4.6 那些"看起来吓人"的提示

| 提示 | 含义 | 怎么办 |
|---|---|---|
| `detached HEAD`（游离头指针） | 你 checkout 到了某个提交而不是分支上 | 想保留改动就 `git switch -c 新分支名`；本项目里 `Spigot-Server` 出现它是正常的 |
| `fatal: cannot force update the branch 'upstream' used by worktree` | 脚本想改的 `upstream` 分支正好是当前检出分支 | 无害，脚本继续往下跑（我们已验证 4 套补丁仍然全部应用成功） |
| `warning: LF will be replaced by CRLF` | Windows 换行符转换 | 本项目**必须**关掉：`git config core.autocrlf false` |
| `Your branch is ahead of 'origin/ver/1.8.8' by N commits` | 你有 N 个提交没推送 | `git push` |

---

## 5. 换电脑：从零复现（5 步）

### 5.1 装三个东西

1. **Git for Windows**（自带 Git Bash，按默认装）
2. **JDK 8**（Temurin 8，解压版即可；1.8.8 的构建和运行都只认 8）
3. **Maven 3.9.x**（解压版即可，不用配环境变量）

### 5.2 拉代码

```bash
mkdir -p /c/Users/<你>/IdeaProjects && cd /c/Users/<你>/IdeaProjects
git clone --branch ver/1.8.8 --single-branch https://github.com/egymouse/Paper-archive.git Paper-archive
cd Paper-archive
git config core.autocrlf false          # 关键：补丁文件必须是 LF
```

### 5.3 改两个路径

编辑 `windows\env.sh`，把 `PAPER_JAVA8` / `PAPER_MAVEN` 改成你自己电脑上的路径。

### 5.4 一键构建

```bash
bash windows/build-all.sh
```

它等于依次执行：`submodule update` → `remap.sh` → `decompile.sh` → `init.sh`
→ `newApplyPatches.sh` → `mvn clean install` → `paperclip.sh`。
首次会下载依赖（几分钟），之后有缓存就快得多。

### 5.5 验证

```bash
ls -l paperclip.jar
grep -r "PacketPlayOutExhaustion" PaperSpigot-Server/src/main/java/net/minecraft/server/ | head
```

> **如果 `~/.m2` 是空的**，先把 `windows\settings-maven.xml` 复制成
> `C:\Users\<你>\.m2\settings.xml`。
> 里面补了三个已经下线的老仓库/协议：Spigot Nexus（`bungeecord-chat:1.8-SNAPSHOT`）、
> PaperMC 公共仓库（Paperclip 插件）、Clojars 的 https 镜像（`jbsdiff`）。
> 少了它，编译会在 API 阶段和打包阶段各挂一次。

---

## 6. 这次在这台电脑上踩过的坑（都已修好，记下来免得下次重踩）

| 坑 | 现象 | 修法 |
|---|---|---|
| **CRLF 换行** | `git am` 打补丁各种 "patch does not apply"；patch 文件里混进 `\r` | 仓库级 `core.autocrlf=false` + `checkout-index -a -f` 重写一遍工作区 |
| **Maven 看不懂 MSYS 路径** | `-Dfile=/c/Users/...` 变成 `C:\c\Users\...`，install 失败 | `windows\mvn` 包装器用 `cygpath -w` 转换 |
| **系统 JAVA_HOME 是 JDK 25** | 编译 1.8.8 直接报错 | 包装器里强制 `JAVA_HOME=JDK8` |
| **`repo.md-5.net` 已下线** | 依赖解析一直 404 再回退，很慢 | `~/.m2/settings.xml` 补 Spigot Nexus + PaperMC 仓库 |
| **Spigot 仓库只写在 `pluginRepositories`** | `bungeecord-chat:1.8-SNAPSHOT` 找不到，API 模块编译失败 | 同上，用 settings.xml 的 profile 追加 `<repositories>` |
| **Paperclip 插件仓库 403** | `papermc.io/repo/...` 已废弃 | settings.xml 里加 `repo.papermc.io` 的 `<pluginRepositories>` |
| **Mojang 原版 jar 链接失效** | `remap.sh` 下载不到 1.8.8.jar | 你早就把这个 jar 提交进仓库了，`remap.sh` 被改成直接 `cp 1.8.8.jar`（你的 commit `7781117`） |
| **重复补丁** | `Spigot-API-Patches` 有 23 个文件，但只有 22 个提交 | `0021` 和 `0022` 是同一个补丁（上游遗留问题），`git am` 会提示 "No changes -- Patch already applied"，无害；`rebuildPatches.sh` 会把它清理掉 |
| **specialsource 插件报错** | `Invalid artifact dependency name, must be ... deprecation-mappings.csrg` | 你在 `0104` 补丁里注释掉了这个插件；它只做"旧废弃 API 名字重映射"，不影响编译和运行 |
| **`paperclip.sh` 不带参数** | `cd: null directory`，随后 `vanillaMinecraft jar does not exist!`（Maven 收到 `/Paperclip/minecraft_server.1.8.8.jar`），最后还打印假的 "Build success!"、`cp: cannot stat` | 已加固：`basedir` 默认取脚本所在目录、校验两个 jar 存在、用 `cygpath -w` 转 Windows 路径、失败退出非零且只在真的复制成功后报成功。旧写法 `./paperclip.sh "$(pwd)"` 仍然有效 |
| **Clojars 是 http 地址** | `Blocked mirror for repositories: [clojars (http://clojars.org/repo)]` | Paperclip 依赖 `org.jbsdiff:jbsdiff` 来自 Clojars；在 `settings.xml` 里加 `<mirror>` 指到 `https://repo.clojars.org/` |
| **Maven 报 "0 B at 0 B/s"** | 看起来像下载了空文件 | 其实多半是"本地已有、只是校验"的假象；核对 `~/.m2` 里文件大小即可，不用慌 |

---

## 7. 速查卡

```bash
# 我现在在哪个分支 / 有多少补丁没推
git status -sb

# 看补丁列表（PaperSpigot-Server = 你的 104 个补丁）
cd PaperSpigot-Server && git log --oneline | head -20

# 新补丁
cd PaperSpigot-Server && git add -A && git commit -m "标题" && cd .. && ./rebuildPatches.sh

# 改老补丁
cd PaperSpigot-Server && git rebase -i upstream/upstream

# 编译
mvn -o -B -pl PaperSpigot-Server install -DskipTests

# 打包成能跑的服务端 + 启动
./paperclip.sh "$(pwd)"
windows\run-server.cmd

# 全量重来（干净重建）
rm -rf work Spigot-API Spigot-Server PaperSpigot-API PaperSpigot-Server
bash windows/build-all.sh
```

---

## 8. 附：这台机器上的具体路径

| 东西 | 路径 |
|---|---|
| 仓库 | `C:\Users\clsda\IdeaProjects\Paper-archive` |
| JDK 8 | `C:\Users\clsda\.jdks\jdk8u512-b09` |
| Maven | `C:\Users\clsda\Tools\apache-maven-3.9.16` |
| Maven 设置 | `C:\Users\clsda\.m2\settings.xml` |
| Git Bash | `C:\Program Files\Git\bin\bash.exe` |
| 老的两份备份（可删） | `C:\Users\clsda\IdeaProjects\Paper-archive_dis` / `_dis2` |
