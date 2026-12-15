# Positron Remote Docker（gkhzr0015 / CentOS 7）

在 CentOS 7.9 主机上用 Docker 跑 **Ubuntu 22.04 + Positron Remote Server 2026.12.0-353**，
让 Windows 端 Positron 通过 Remote-SSH 直接连接使用。

## 文件

| 文件 | 作用 |
| --- | --- |
| `Dockerfile` | 多阶段构建：解压 Positron REH 到 `/home/szt/.positron-server/bin/65d5626c70a2be9fa59a10ec373868a232bacaaf`，安装 sshd、Python、R、编译工具 |
| `start-positron.sh` | 容器入口：准备 `/run/sshd`、host key，前台运行 `sshd -D` |
| `bashrc-head` | 拼接到容器 `/home/szt/.bashrc` 开头：conda 初始化块 + 加载 `share_bashrc`（保证非交互 login shell 也能 `conda activate`） |
| `build.sh` | 远程构建镜像 `szt/positron-remote:2026.12.0-353`（硬链接共享 tar 包，不复制数据） |
| `run.sh` | 创建并启动容器 `positron_2026_12`，映射 `3333 -> 22` |

远程目录：`/mnt/NexData_file/home/szt/biosoft/positron/docker-positron/`

## 客户端连接（Windows Positron）

1. `Remote-SSH: Connect to Host...` → 新建 SSH 配置：
   ```
   Host positron-docker
     HostName 172.30.10.211
     Port 3333
     User szt
   ```
2. 密码：`positron`（或使用已挂载的 `~/.ssh/authorized_keys` 中的公钥登录）。
3. 首次连接选择 Linux，连接后打开 `/mnt/NexData_file/...` 下的项目目录即可。

## 容器内环境

- 用户：`szt`（uid/gid 1013），NOPASSWD sudo，密码 `positron`
- 家目录 `/home/szt`：Docker 命名卷 `positron_home`（首次创建时从镜像复制预装好的 `.positron-server`）
- 挂载：`/mnt`、`/mnt/NexData_file/home/szt`（显式单独绑定）、`/data` 原路径读写；宿主机 `/home/szt/miniforge3` 挂到同路径（conda 环境可直接用于 Positron 的 Python 解释器发现）
- 系统：Ubuntu 22.04（glibc 2.35，满足 Positron node 24 的 glibc ≥ 2.28 要求）；Python 3.10 + R 4.1（apt `r-base-core`）
- `~/.bashrc` 顶部（交互判断之前）预置 conda 初始化块与 `share_bashrc` 加载：Positron kallichore 用非交互 login shell 执行 `conda activate <env>` 启动 R kernel（如 rpy），缺少该块会报 `Run 'conda init' before 'conda activate'`

## 运维

```bash
docker ps --filter name=positron_2026_12
docker logs --tail 50 positron_2026_12
docker restart positron_2026_12
docker exec -it -u szt positron_2026_12 bash
```

更换密码：

```bash
docker exec -it -u root positron_2026_12 bash -c "echo 'szt:新密码' | chpasswd"
```

升级 Positron（新版本/新 commit）时需要更新 Dockerfile 中的 `COMMIT` 和 tar 包名后重新 `bash build.sh`。
