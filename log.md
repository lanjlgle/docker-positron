# 项目开发日志（positron）

> 本文件记录项目目标、功能实现与功能间逻辑联系，供后续开发快速复现。
> 约定：功能成型或方案调整后及时更新；内容简明、可复现，不冗余。

## 1. 项目目标

- 在 **CentOS 7.9** 服务器（`gkhzr0015`，`172.30.10.211`）上用 Docker 运行 **Positron Remote Server 2026.12.0-353**（commit `65d5626c70a2be9fa59a10ec373868a232bacaaf`），
  让 Windows 本地 Positron（2026.12.0 build 353）通过 **Remote-SSH** 连接容器使用。
- 背景：CentOS 7 glibc 为 2.17，Positron 自带 Node v24.22.1 及原生模块需要 glibc ≥ 2.28，无法直接运行；容器使用 Ubuntu 22.04（glibc 2.35）绕开限制。

## 2. 环境与约束

| 项 | 值 |
| --- | --- |
| 宿主机 | CentOS 7.9.2009 x86_64，Docker 26.1.4；用户 `szt`（uid/gid 1013，在 docker 组） |
| Positron REH 包 | `/mnt/NexData_file/home/szt/share_data/positron-reh-linux-x64-2026.12.0-353.tar.gz`（486 MB，内含 `vscode-reh-linux-x64/`） |
| 本地客户端 | Positron 2026.12.0-353，Code OSS 1.143.0，commit `65d5626c70a2be9fa59a10ec373868a232bacaaf` |
| 已有容器 | `positron:v2` / `positron_v2`（占用 2222 端口，勿动） |
| 新容器端口 | **3333 -> 22**（初版为 2223，按需求改为 3333） |
| 远程工作目录 | `/mnt/NexData_file/home/szt/biosoft/positron/docker-positron/` |
| 本地文件 | `D:\project\dev\20261215_positron\docker-positron\`（与远程一致） |

## 3. 目录与文件

| 文件 | 说明 |
| --- | --- |
| `docker-positron/Dockerfile` | 多阶段构建镜像 `szt/positron-remote:2026.12.0-353` |
| `docker-positron/start-positron.sh` | 容器入口：建 `/run/sshd`、补 host key、`exec /usr/sbin/sshd -D -e` |
| `docker-positron/build.sh` | 硬链接 tar 包到构建上下文并 `docker build`（不占额外空间） |
| `docker-positron/run.sh` | 创建并启动容器 `positron_2026_12`（含端口、卷、挂载） |
| `docker-positron/README.md` | 使用/运维说明 |
| `docker-positron/bashrc-head` | 容器 `.bashrc` 头部片段：conda 初始化块（含 mamba）+ `share_bashrc` |
| `docker-positron/.gitignore` | 忽略 `build.log`、`build.exit`、`*.tar.gz` 等构建产物 |
| `log.md` | 本文件（本地项目根目录与远程 `docker-positron/log.md` 各一份） |

## 4. 功能实现

### 4.1 镜像（Ubuntu 22.04 + 预装 Positron Server）

- 多阶段构建：`FROM ubuntu:22.04 AS reh` 用 `ADD positron-reh-linux-x64-2026.12.0-353.tar.gz /tmp/reh` 解压，
  最终阶段 `COPY --from=reh --chown=1013:1013 /tmp/reh/vscode-reh-linux-x64 /home/szt/.positron-server/bin/65d5626c70a2be9fa59a10ec373868a232bacaaf`。
- APT：`sed` 把 `archive.ubuntu.com` / `security.ubuntu.com` 换成 `http://mirrors.tuna.tsinghua.edu.cn/ubuntu/`（基础镜像无 ca-certificates，必须用 HTTP；aliyun 实测仅 38 KB/s，tuna/ustc 约 3 MB/s）。
- 安装包：`openssh-server sudo ca-certificates curl wget git less procps locales tzdata xz-utils build-essential pkg-config python3 python3-dev python3-pip python3-venv r-base-core libcurl4-openssl-dev libssl-dev libxml2-dev libfontconfig1-dev libfreetype6-dev libpng-dev libjpeg-dev libtiff-dev fontconfig fonts-dejavu-core vim-tiny unzip zip libsecret-1-0`。
- 时区 `Asia/Shanghai`，locale `en_US.UTF-8`；用户 `szt`（uid/gid 1013，`/bin/bash`，密码 `positron`，NOPASSWD sudo）。
- sshd 配置：`PasswordAuthentication yes`、`PubkeyAuthentication yes`、`UsePAM no`、`AllowUsers szt`、`AllowTcpForwarding yes`、`AllowAgentForwarding yes`、`X11Forwarding yes`、`Subsystem sftp internal-sftp`、`UseDNS no`；`ssh-keygen -A` 预生成 host key。
- 镜像大小约 **2.01 GB**。

### 4.2 容器启动

```bash
cd /mnt/NexData_file/home/szt/biosoft/positron/docker-positron
bash build.sh    # 构建镜像
bash run.sh      # 创建并启动容器（已存在则提示）
```

`run.sh` 关键参数：

```bash
docker run -d --name positron_2026_12 --hostname positron-docker --restart unless-stopped \
  -p 3333:22 \
  -v positron_home:/home/szt \
  -v /mnt:/mnt \
  -v /mnt/NexData_file/home/szt:/mnt/NexData_file/home/szt \
  -v /data:/data \
  -v /home/szt/miniforge3:/home/szt/miniforge3 \
  -v /home/szt/.ssh:/home/szt/.ssh:ro \
  szt/positron-remote:2026.12.0-353
```

- 命名卷 `positron_home` 挂在 `/home/szt`：首次创建时 Docker 自动把镜像里预装的 `.positron-server` 复制进卷；与宿主机 `~/.positron-server`（此前 glibc 2.28 patchelf 补丁版）完全隔离。
- `/home/szt/miniforge3` 嵌套挂载同路径，容器内可直接发现宿主机 conda 环境（rpy/spRNA/tiff/tools）。
- `/mnt`、`/data` 原路径读写，项目数据与 `/mnt/NexData_file/home/szt/share_data/` 可直接访问；`/mnt/NexData_file/home/szt` 另做显式绑定（嵌套在 `/mnt` 之下，同路径读写）。
- 宿主机 `~/.ssh` 只读挂入，宿主机 `authorized_keys` 中的公钥也可登录容器。

### 4.3 容器内 R console（conda env `rpy`）无法启动的修复

- 现象：Positron 连接容器后选择 `/home/szt/miniforge3/envs/rpy/bin/R`，R kernel 启动失败。
- 根因：Positron R 扩展识别到 conda 环境，kallichore 用非交互 login shell 执行 `conda activate /home/szt/miniforge3/envs/rpy`；而 `conda activate` 依赖 shell 函数，容器 `~/.bashrc` 无 `conda init` 块，且 Ubuntu 默认 `.bashrc` 开头有“非交互 shell 直接 return”，追加到末尾的 init 块也会被跳过 → 落到 condabin 报 `Run 'conda init' before 'conda activate'`。
- 修复：把 conda 初始化块（`conda shell.bash hook` 回退 `etc/profile.d/conda.sh` + 加载 `mamba.sh`）和 `share_bashrc` 加载行放到 `/home/szt/.bashrc` **最开头**（`case $- in *i*) ... return;; esac` 之前）；原文件备份为 `~/.bashrc.orig`。
  - 固化到镜像：片段存为 `docker-positron/bashrc-head`，Dockerfile 在创建用户后 `cat /tmp/bashrc-head /home/szt/.bashrc > /tmp/bashrc.new && mv` 覆盖。
  - 远程仓库提交并补齐 GitHub 推送。
- 验证（容器内）：

```bash
docker exec -u szt -e HOME=/home/szt positron_2026_12 bash -lc \
  'conda activate /home/szt/miniforge3/envs/rpy && echo "activate OK: $CONDA_DEFAULT_ENV" && which R && R --version | head -1'
# 输出：activate OK: rpy / .../envs/rpy/bin/R / R version 4.3.2
bash -lc 'echo "$PATH" | grep opencode; echo "NODE_OPTIONS=$NODE_OPTIONS"'   # share_bashrc 生效
```

- 验证后在 Positron 中 `Restart R Session`（必要时重新连接 SSH）即可使用 R console。

### 4.4 构建注意

- 首次构建用 aliyun + 前台运行，因镜像源极慢且 SSH 会话断开而中止；改为 **tuna 源 + nohup 后台构建**（`build.exit` 记录退出码，`build.log` 记录日志）。
- 远程执行长任务建议 `nohup ... &`，避免 SSH 断开导致中断；不要在 exec.mjs 命令里直接写 `$` 变量（PowerShell 会展开），应写脚本文件再 base64 推送执行。

## 5. 验证结果（2026-12-15）

- `docker ps`：`positron_2026_12 | Up | 0.0.0.0:3333->22/tcp`，`restart=unless-stopped`。
- 容器内（`docker exec -u szt -e HOME=/home/szt positron_2026_12`）：
  - `node --version` → `v24.22.1`
  - `bin/positron-server --version` → `Positron: 2026.12.0 build 353` / `Positron SHA: 65d5626c70a2be9fa59a10ec373868a232bacaaf` / `Code OSS: 1.143.0`
  - `/etc/os-release` → `Ubuntu 22.04.5 LTS`
- SSH 登录测试（宿主机 `127.0.0.1:3333`，`szt` / `positron`）：成功，`hostname` = `positron-docker`，`whoami` = `szt`。
- 服务器试启动 `bin/positron-server --start-server --host=127.0.0.1 --port=0 --connection-token=testtoken --telemetry-level=off`：日志出现 `Bootstrap extensions installed successfully`、`Extension host agent started.`，无 glibc/原生模块报错。

## 6. 客户端连接（Windows Positron）

在 Windows 的 `~/.ssh/config` 加入（或在 Remote-SSH 里新建）：

```
Host positron-docker
  HostName 172.30.10.211
  Port 3333
  User szt
```

Remote-SSH 连接 `positron-docker`，密码 `positron`；首次连接选择 Linux。客户端检测到 `~/.positron-server/bin/<commit>/` 已存在会直接启动，不再下载 server。
打开远程目录 `/mnt/NexData_file/home/szt/...` 即可；Python/R 解释器可从系统（3.10 / R 4.1）或挂载的 `~/miniforge3` 环境选择。

## 7. 功能之间的逻辑联系

- 客户端 Remote-SSH 只认 `~/.positron-server/bin/<client commit>/bin/positron-server`：镜像预解压到该路径 → 无需客户端在线下载（Positron REH 不走微软源）。
- 容器 Ubuntu 22.04 glibc 2.35 ≥ Node 24 所需 2.28，原生模块（sqlite3、node-pty、spdlog、pet/ark/kcserver）直接可运行，不需要宿主机那套 patchelf/glibc 2.28 兼容层。
- 命名卷隐藏不了镜像内容：靠 Docker 卷初始化机制把预装 server 放进卷；重建容器只要复用卷或新建空卷都能得到完整 server。
- 挂载 `~/miniforge3` 使 conda 前缀路径与宿主机一致，环境内 shebang 不失效，Positron 发现解释器即可直接用。

## 8. 运维与升级

```bash
docker ps --filter name=positron_2026_12
docker logs --tail 50 positron_2026_12
docker restart positron_2026_12
docker exec -it -u szt positron_2026_12 bash
docker exec -it -u root positron_2026_12 bash -c "echo 'szt:新密码' | chpasswd"
```

- 升级 Positron：修改 `Dockerfile` 的 `COMMIT` 与 tar 名（新包放 `/mnt/NexData_file/home/szt/share_data/`），更新 `build.sh`/`run.sh` 中镜像 tag 后重新构建；或清空 `positron_home` 卷（`docker rm -f positron_2026_12 && docker volume rm positron_home`）再 `bash run.sh`。
- 若在容器内 `sudo apt install` 安装的软件或 Positron 扩展更新，均落在容器/卷内，删容器不丢卷内数据。

### 8.1 Git 版本管理

- 远程 `docker-positron/` 目录本身是 git 仓库（`git version 1.8.3.1`，作者 `lanjlgle <lanjlgle@163.com>`），`log.md` 同步保存在仓库根目录并纳入版本管理。
- `.gitignore` 排除：`build.log`、`build.exit`、`*.tar.gz`、`*.tar.xz`、`*.tar.bz2`、`*.tar`、编辑器临时文件。
- 远程提交：

```bash
cd /mnt/NexData_file/home/szt/biosoft/positron/docker-positron
git add -A
git commit -m "更新说明"
git log --oneline
```

- 同步 `log.md` 到远程（本地 PowerShell 用 base64 推送，避免引号/中文编码问题）：

```powershell
$b = [Convert]::ToBase64String([IO.File]::ReadAllBytes("D:\project\dev\20261215_positron\log.md"))
node C:\Users\szt\.config\opencode\pty\exec.mjs --cmd "echo $b | base64 -d > /mnt/NexData_file/home/szt/biosoft/positron/docker-positron/log.md"
```

## 9. 变更记录

| 日期 | 变更内容 |
| --- | --- |
| 2026-12-15 | 初始化 `log.md` |
| 2026-12-15 | 调研 CentOS 7 运行 Node 24 方案（unofficial-builds glibc-217 / conda-forge） |
| 2026-12-15 | 在持久终端确认服务器地址 `gkhzr0015 / 172.30.10.211` |
| 2026-12-15 | 编写 Dockerfile/start-positron.sh/build.sh/run.sh/README.md 并上传远程 `docker-positron/` |
| 2026-12-15 | 切换 tuna 镜像源并后台构建成功：`szt/positron-remote:2026.12.0-353`（2.01 GB） |
| 2026-12-15 | 创建并启动容器 `positron_2026_12`（2223->22），SSH 登录与 server 启动验证通过 |
| 2026-12-15 | 按需求将端口由 2223 改为 **3333**：重建容器（保留 `positron_home` 卷），验证 3333 登录正常 |
| 2026-12-15 | 按需求在启动挂载中显式加入 `/mnt/NexData_file/home/szt:/mnt/NexData_file/home/szt`，重建容器并验证 |
| 2026-12-15 | 同步 `log.md` 到远程仓库根目录，并在远程 git 仓库重新提交 |
| 2026-12-15 | 修复容器内 conda 环境（rpy）R kernel 启动失败：在 `~/.bashrc` 顶部加入 conda 初始化块与 `share_bashrc`；固化到 `bashrc-head` + Dockerfile 并重建镜像 |
