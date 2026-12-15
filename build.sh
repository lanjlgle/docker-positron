#!/bin/bash
# 在 gkhzr0015 上构建镜像；在 docker-positron/ 目录内执行
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC=/mnt/NexData_file/home/szt/share_data/positron-reh-linux-x64-2026.12.0-353.tar.gz
TARBALL=positron-reh-linux-x64-2026.12.0-353.tar.gz
IMAGE=szt/positron-remote:2026.12.0-353

cd "$HERE"
if [ ! -e "$TARBALL" ]; then
    ln "$SRC" "$TARBALL" 2>/dev/null || cp "$SRC" "$TARBALL"
fi

docker build -t "$IMAGE" .
docker image ls "$IMAGE"
