# Positron Remote Server 2026.12.0-353 (commit 65d5626c...) on Ubuntu 22.04 (glibc 2.35)
# 解决 CentOS 7 (glibc 2.17) 无法运行新版 Positron Server 的问题。
FROM ubuntu:22.04 AS reh

ADD positron-reh-linux-x64-2026.12.0-353.tar.gz /tmp/reh

FROM ubuntu:22.04

ARG COMMIT=65d5626c70a2be9fa59a10ec373868a232bacaaf
ENV DEBIAN_FRONTEND=noninteractive \
    TZ=Asia/Shanghai \
    LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8

# 基础镜像尚无 ca-certificates，先走 HTTP 镜像源（apt 仍会校验 GPG 签名）
RUN sed -i 's|http://archive.ubuntu.com/ubuntu/|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g; s|http://security.ubuntu.com/ubuntu/|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g' /etc/apt/sources.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      openssh-server sudo ca-certificates curl wget git less procps locales tzdata xz-utils \
      build-essential pkg-config \
      python3 python3-dev python3-pip python3-venv \
      r-base-core \
      libcurl4-openssl-dev libssl-dev libxml2-dev libfontconfig1-dev libfreetype6-dev \
      libpng-dev libjpeg-dev libtiff-dev \
      fontconfig fonts-dejavu-core \
      vim-tiny unzip zip libsecret-1-0 \
 && locale-gen en_US.UTF-8 \
 && ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
 && echo Asia/Shanghai > /etc/timezone \
 && rm -rf /var/lib/apt/lists/*

# 用户 szt：uid/gid 1013 与宿主机一致，便于读写挂载的数据目录
RUN groupadd -g 1013 szt \
 && useradd -m -u 1013 -g 1013 -s /bin/bash szt \
 && echo 'szt:positron' | chpasswd \
 && echo 'szt ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/szt \
 && chmod 440 /etc/sudoers.d/szt \
 && install -d -m 700 -o 1013 -g 1013 /home/szt/.ssh

# 在 .bashrc 的“非交互 shell 直接 return”之前放入 conda 初始化块与 share_bashrc，
# 使 Positron kallichore 通过非交互 login shell 执行 `conda activate <env>` 时可用
COPY bashrc-head /tmp/bashrc-head
RUN cat /tmp/bashrc-head /home/szt/.bashrc > /tmp/bashrc.new \
 && mv /tmp/bashrc.new /home/szt/.bashrc \
 && rm -f /tmp/bashrc-head \
 && chown 1013:1013 /home/szt/.bashrc \
 && chmod 644 /home/szt/.bashrc

# 预装 Positron REH server，桌面客户端检测到后直接使用，不再自行下载
COPY --from=reh --chown=1013:1013 /tmp/reh/vscode-reh-linux-x64 /home/szt/.positron-server/bin/${COMMIT}

# sshd 配置（容器内无 systemd，直接以 sshd -D 运行）
RUN mkdir -p /run/sshd /etc/ssh/sshd_config.d \
 && ssh-keygen -A \
 && { \
      echo 'Port 22'; \
      echo 'ListenAddress 0.0.0.0'; \
      echo 'HostKey /etc/ssh/ssh_host_rsa_key'; \
      echo 'HostKey /etc/ssh/ssh_host_ecdsa_key'; \
      echo 'HostKey /etc/ssh/ssh_host_ed25519_key'; \
      echo 'PidFile /run/sshd.pid'; \
      echo 'PermitRootLogin no'; \
      echo 'PubkeyAuthentication yes'; \
      echo 'AuthorizedKeysFile .ssh/authorized_keys'; \
      echo 'PasswordAuthentication yes'; \
      echo 'PermitEmptyPasswords no'; \
      echo 'KbdInteractiveAuthentication no'; \
      echo 'UsePAM no'; \
      echo 'AllowUsers szt'; \
      echo 'AllowTcpForwarding yes'; \
      echo 'AllowAgentForwarding yes'; \
      echo 'X11Forwarding yes'; \
      echo 'GatewayPorts no'; \
      echo 'PermitTunnel no'; \
      echo 'UseDNS no'; \
      echo 'PrintMotd no'; \
      echo 'AcceptEnv LANG LC_* TZ'; \
      echo 'MaxSessions 64'; \
      echo 'MaxStartups 32:30:100'; \
      echo 'ClientAliveInterval 60'; \
      echo 'ClientAliveCountMax 10'; \
      echo 'Subsystem sftp internal-sftp'; \
    } > /etc/ssh/sshd_config

COPY start-positron.sh /usr/local/bin/start-positron.sh
RUN chmod 755 /usr/local/bin/start-positron.sh

EXPOSE 22
WORKDIR /home/szt
CMD ["/usr/local/bin/start-positron.sh"]
