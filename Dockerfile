FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive

# 1. Minimal bootstrap tools (matches PikaOS repo-tools/docker-images escape-hatch)
RUN apt-get update -y && \
    apt-get install -y --no-install-recommends \
      ca-certificates curl wget gnupg apt-utils desktop-file-utils linux-base && \
    rm -rf /etc/apt/sources.list.d/* && \
    printf '## Deprecated in PikaOS; see /etc/apt/sources.list.d/system.sources\n' > /etc/apt/sources.list

COPY pika-keyring.gpg.key /etc/apt/keyrings/pika-keyring.gpg.key

# 2. Converge container onto PikaOS archive (ppa.pika-os.com)
RUN chmod 0644 /etc/apt/keyrings/pika-keyring.gpg.key && \
    printf '%s\n' \
      'X-Repolib-Name: PikaOS System Sources' \
      'Enabled: yes' \
      'Types: deb' \
      'URIs: https://ppa.pika-os.com/' \
      'Suites: pika' \
      'Components: nest raven parrot cockatiel pigeon' \
      'X-Repolib-ID: system' \
      'X-Repolib-Default-Mirror: https://ppa.pika-os.com/' \
      'Signed-By: /etc/apt/keyrings/pika-keyring.gpg.key' \
      > /etc/apt/sources.list.d/system.sources && \
    mkdir -p /etc/apt/preferences.d && \
    printf 'Package: *\nPin: release a=pika,c=nest\nPin-Priority: 1001\n' > /etc/apt/preferences.d/0-pika-nest-settings && \
    printf 'Package: *\nPin: release a=pika,c=cockatiel\nPin-Priority: 1002\n' > /etc/apt/preferences.d/0-pika-cockatiel-settings && \
    apt-get update -y && \
    apt-get install -y --allow-downgrades --no-install-recommends --no-install-suggests \
      -o Dpkg::Options::="--force-confnew" tzdata base-files && \
    apt-get full-upgrade -y --allow-downgrades --no-install-recommends --no-install-suggests \
      -o Dpkg::Options::="--force-confnew" -o Dpkg::Options::="--force-overwrite" && \
    rm -f /etc/apt/preferences.d/0-pika-nest-settings /etc/apt/preferences.d/0-pika-cockatiel-settings && \
    apt-get install -y --allow-downgrades --no-install-recommends --no-install-suggests \
      -o Dpkg::Options::="--force-confnew" pika-sources && \
    apt-get update -y && \
    apt-get full-upgrade -y --allow-downgrades --no-install-recommends --no-install-suggests \
      -o Dpkg::Options::="--force-confnew"

# 3. Install pika-builder + linux-pikaos-7.3 kernel build dependencies
RUN apt-get update -y && \
    apt-get install -y --allow-downgrades --no-install-recommends \
      -o Dpkg::Options::="--force-confnew" \
      build-essential devscripts debhelper quilt fakeroot dpkg-dev \
      bc bison flex kmod cpio rsync xz-utils zstd lz4 python3 \
      curl wget git ca-certificates \
      libssl-dev libelf-dev libncurses-dev libdw-dev libclang-dev pkg-config \
      sbsigntool pahole clang llvm rustc cargo bindgen && \
    RUSTC_VER="$(dpkg-query -W -f='${Version}' rustc)" && \
    (apt-get install -y --no-install-recommends "rust-src=${RUSTC_VER}" || apt-get install -y --no-install-recommends rust-src) && \
    PIKA_LLVM_MAJOR="$(clang -dumpversion | cut -d. -f1)" && \
    apt-get install -y --no-install-recommends "lld-${PIKA_LLVM_MAJOR}" && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/* /tmp/* /var/tmp/*
