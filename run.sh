#!/bin/bash
# 创建并启动 Positron Docker 容器（在 gkhzr0015 上执行）
set -euo pipefail

IMAGE=szt/positron-remote:2026.12.0-353
NAME=positron_2026_12

if docker ps -a --format '{{.Names}}' | grep -qx "$NAME"; then
    echo "container $NAME already exists; use: docker start $NAME  (or docker rm -f $NAME first)"
    exit 0
fi

docker volume create positron_home >/dev/null
docker run -d --name "$NAME" \
    --hostname positron-docker \
    --restart unless-stopped \
    -p 3333:22 \
    -v positron_home:/home/szt \
    -v /mnt:/mnt \
    -v /mnt/NexData_file/home/szt:/mnt/NexData_file/home/szt \
    -v /data:/data \
    -v /home/szt/miniforge3:/home/szt/miniforge3 \
    -v /home/szt/.ssh:/home/szt/.ssh:ro \
    "$IMAGE"

docker ps --filter "name=$NAME" --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
