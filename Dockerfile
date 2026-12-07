# Build environment for the Check Point L-71 OpenWrt image.
FROM debian:13

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        bc \
        bison \
        bzip2 \
        ca-certificates \
        ccache \
        clang \
        cpio \
        curl \
        file \
        flex \
        g++ \
        g++-multilib \
        gawk \
        gcc-multilib \
        gettext \
        git \
        libelf-dev \
        liblzma-dev \
        libncurses-dev \
        libpython3-dev \
        libssl-dev \
        libtool-bin \
        perl \
        pkg-config \
        python3 \
        python3-full \
        python3-setuptools \
        quilt \
        rsync \
        swig \
        unzip \
        wget \
        xz-utils \
        zlib1g-dev \
        zstd \
    && rm -rf /var/lib/apt/lists/*

# Match the host user's UID/GID so that /out remains writable.
ARG UID=1000
ARG GID=1000
RUN set -eu; \
    if ! getent group "$GID" >/dev/null; then groupadd -g "$GID" builder; fi; \
    useradd -u "$UID" -g "$GID" -m -s /bin/bash builder; \
    mkdir -p /home/builder/openwrt /home/builder/.ccache /out; \
    chown -R "$UID:$GID" /home/builder /out

USER builder
ENV CCACHE_DIR=/home/builder/.ccache
WORKDIR /home/builder/openwrt
