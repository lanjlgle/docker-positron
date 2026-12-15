#!/bin/bash
# 容器入口：准备 sshd 运行环境并以 daemon 方式前台运行
set -e

mkdir -p /run/sshd
chmod 0755 /run/sshd

# 镜像构建时已生成 host key；若被挂载覆盖则补生成
for t in rsa ecdsa ed25519; do
    key="/etc/ssh/ssh_host_${t}_key"
    if [ ! -f "$key" ]; then
        ssh-keygen -q -t "$t" -N "" -f "$key"
    fi
done

# 挂载卷可能改变属主，确保家目录可写
chown 1013:1013 /home/szt 2>/dev/null || true

echo "[start-positron] starting sshd on port 22 (user szt)"
exec /usr/sbin/sshd -D -e
