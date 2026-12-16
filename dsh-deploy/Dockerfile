# dsh 版本 pin 在这一行;升级时改这里,再执行 ./dsh.sh update(重建镜像 + 容器)
ARG DSH_VERSION=0.3.0-rc.2
FROM smanx/deepseek-harness:${DSH_VERSION}

# 国内源:实测 apt 走官方源 update 要 40s;不需要就在 build 时传 --build-arg APT_MIRROR= --build-arg PIP_INDEX=
ARG APT_MIRROR=mirrors.tuna.tsinghua.edu.cn
ARG PIP_INDEX=https://pypi.tuna.tsinghua.edu.cn/simple
# C.UTF-8 是 glibc 内置的,不用装 locales。
# bookworm 的 pip 默认拒绝往系统 Python 装包(PEP 668),开了 agent 才能直接 pip install;
# 装进容器层的包重建后会丢,要持久的放 /workspace 下的 venv。
ENV LANG=C.UTF-8 TZ=Asia/Shanghai PIP_BREAK_SYSTEM_PACKAGES=1

# 在 smanx 裸镜像(Debian 12,只有 88 个包,连 git/curl 都没有)上补常用工具,约 +234MB。
# 刻意不装 build-essential(+316MB)/ python3-dev(+77MB):pip 包基本都有 wheel,
# 偶尔要编译时在容器里临时 apt-get install 即可(重建后消失)。
RUN set -eux; \
    [ -z "$APT_MIRROR" ] || sed -i "s|deb.debian.org|$APT_MIRROR|g" /etc/apt/sources.list.d/debian.sources; \
    apt-get update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      openssh-client rsync \
      git curl wget ca-certificates \
      python3 python3-pip python3-venv \
      procps lsof file tree jq ripgrep vim-tiny less unzip zip \
      htop strace nano tmux openssl socat netcat-openbsd dnsutils; \
    [ -z "$PIP_INDEX" ] || printf '[global]\nindex-url = %s\n' "$PIP_INDEX" > /etc/pip.conf; \
    printf 'Host *\n  StrictHostKeyChecking accept-new\n' > /etc/ssh/ssh_config.d/99-dsh.conf; \
    ln -s /usr/bin/vim.tiny /usr/local/bin/vim; \
    apt-get clean; rm -rf /var/lib/apt/lists/*
