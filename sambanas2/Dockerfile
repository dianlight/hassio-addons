ARG BUILD_FROM=ghcr.io/hassio-addons/base:21.1.1@sha256:862209aff748649e600fc995449849739edc9777e28ffd0b24cf37bc4f39e9fd
ARG BUILD_DATE=""
ARG BUILD_DESCRIPTION=""
ARG BUILD_NAME=""
ARG BUILD_REF=""
ARG BUILD_REPOSITORY="dianlight/hassio-addons"
ARG BUILD_VERSION=""
ARG SAMBA_VERSION=distribution
ARG HA_CLI_VERSION=6.1.1

# QUIC Builder Stage (only if SAMBA_VERSION is not "distribution")
# hadolint ignore=DL3006
FROM ${BUILD_FROM} AS quic_builder

ARG SAMBA_VERSION=distribution

SHELL ["/bin/bash", "-eo", "pipefail", "-c"]

# Create directory that will be copied (ensures COPY doesn't fail)
RUN mkdir -p /usr/local/quic

# Install QUIC build dependencies only if we need to compile Samba with QUIC support
RUN if [ "$SAMBA_VERSION" != "distribution" ]; then \
    apk upgrade --no-cache \
    && apk add --no-cache \
    build-base \
    cmake \
    git \
    linux-headers \
    autoconf \
    automake \
    libtool \
    pkgconfig \
    openssl-dev \
    gnutls-dev \
    elfutils-dev \
    && cd /tmp \
    && git clone --depth 1 --single-branch https://github.com/lxin/quic.git \
    && cd quic \
    && ./autogen.sh \
    && sed -i "s/as_fn_error \\\$? \"no kernel-devel found\" \"\\\$LINENO\" 5/echo \"Skipping kernel-devel check\"/" configure \
    && ./configure --prefix=/usr/local/quic --disable-kernel-check \
    && make -C libquic -j"$(nproc)" \
    && make -C libquic install \
    && strip /usr/local/quic/lib/*.so* 2>/dev/null || true \
    && rm -rf /tmp/quic \
    ; fi

# Samba Builder Stage (only if SAMBA_VERSION is not "distribution")
# hadolint ignore=DL3006
FROM ${BUILD_FROM} AS samba_builder

ARG SAMBA_VERSION=distribution

SHELL ["/bin/bash", "-eo", "pipefail", "-c"]

# Create directory that will be copied (ensures COPY doesn't fail)
RUN mkdir -p /usr/local/samba

# Install Samba build dependencies only if we need to compile Samba
RUN if [ "$SAMBA_VERSION" != "distribution" ] && [ "$SAMBA_VERSION" != "edge" ]; then \
    apk upgrade --no-cache \
    && apk add --no-cache \
    build-base \
    python3-dev \
    talloc-dev \
    tevent-dev \
    tdb-dev \
    popt-dev \
    iniparser-dev \
    libarchive-dev \
    libbsd-dev \
    openldap-dev \
    cups-dev \
    avahi-dev \
    gnutls-dev \
    libgcrypt-dev \
    gpgme-dev \
    acl-dev \
    attr-dev \
    libcap-dev \
    jansson-dev \
    json-c-dev \
    krb5-dev \
    openssl-dev \
    zlib-dev \
    perl \
    perl-parse-yapp \
    pkgconfig \
    flex \
    bison \
    docbook-xsl \
    libxslt \
    python3 \
    py3-pip \
    wget \
    cmocka-dev \
    && python3 -m pip install --no-cache-dir dnspython==2.9.2 \
    && cd /tmp \
    && wget -q "https://download.samba.org/pub/samba/stable/samba-${SAMBA_VERSION}.tar.gz" \
    && tar -xzf "samba-${SAMBA_VERSION}.tar.gz" \
    && cd "samba-${SAMBA_VERSION}" \
    && ./configure \
    --prefix=/usr/local/samba \
    --sysconfdir=/etc/samba \
    --localstatedir=/var \
    --with-configdir=/etc/samba \
    --with-lockdir=/var/lock/samba \
    --with-piddir=/var/run/samba \
    --with-cachedir=/var/cache/samba \
    --with-privatedir=/etc/samba/private \
    --with-logfilebase=/var/log/samba \
    --with-pammodulesdir=/lib/security \
    --enable-fhs \
    --without-ad-dc \
    --disable-fault-handling \
    --with-shared-modules='!vfs_snapper' \
    --without-systemd \
    --disable-python \
    --without-ldap \
    --without-ldb-lmdb \
    --without-pam \
    --without-ads \
    --disable-cups \
    --disable-iprint \
    --disable-avahi  \
    --without-gettext \
    && make -j"$(nproc)" \
    && make install \
    && find /usr/local/samba -type f -executable -exec strip --strip-unneeded {} + 2>/dev/null || true \
    && rm -rf /tmp/samba-* \
    ; fi

# hadolint ignore=DL3006
FROM ${BUILD_FROM}

# Set shell
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Environment variables
ENV \
    HOME="/root" \
    LANG="C.UTF-8" \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_FIND_LINKS=https://wheels.home-assistant.io/musllinux/ \
    PIP_NO_CACHE_DIR=1 \
    PIP_PREFER_BINARY=1 \
    PS1="$(whoami)@$(hostname):$(pwd)$ " \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    S6_BEHAVIOUR_IF_STAGE2_FAILS=2 \
    S6_CMD_WAIT_FOR_SERVICES_MAXTIME=0 \
    S6_CMD_WAIT_FOR_SERVICES=1 \
    S6_KILL_GRACETIME=30000 \
    S6_SYNC_DISKS=1 \
    CPATH="/usr/local/include" \
    LIBRARY_PATH="/usr/local/lib" \
    TERM="xterm-256color"

# Setup base
ARG BUILD_ARCH=amd64
ARG HA_CLI_VERSION=6.1.1
ARG SRAT_VERSION=2026.12.0
ARG SAMBA_VERSION=distribution
ARG SMARTMONTOOLS_SDK_VERSION=8.0.2-pre.541

# Copy compiled binaries from builder stages
#COPY --from=builder_wsdd /usr/sbin/wsdd2 /usr/sbin/
COPY --from=quic_builder /usr/local/quic/ /usr/local/quic/
COPY --from=samba_builder /usr/local/samba/ /usr/local/samba/

# Install Samba - either from distribution packages or use compiled binaries
# Upgrade base first to avoid libssl3/libcrypto3 vs openssl version skew
# TEMP-BUILD-WORKAROUND: base:21.0.x may pin libcrypto3/libssl3 in world while
# Alpine serves a newer openssl — lift the pins before adding packages.
RUN apk upgrade --no-cache \
    && apk add --no-cache -u libcrypto3 libssl3 \
    && if [ "$SAMBA_VERSION" = "distribution" ]; then \
    apk add --no-cache \
    samba-common-tools \
    samba-server \
    samba-client \
    openssl; \
    elif [ "$SAMBA_VERSION" = "edge" ]; then \
    # Add Alpine edge repository and install Samba from edge branch \
    echo "https://dl-cdn.alpinelinux.org/alpine/edge/main" >> /etc/apk/repositories \
    && echo "https://dl-cdn.alpinelinux.org/alpine/edge/community" >> /etc/apk/repositories \
    && apk add --no-cache \
    --repository=https://dl-cdn.alpinelinux.org/alpine/edge/main \
    --repository=https://dl-cdn.alpinelinux.org/alpine/edge/community \
    samba-common-tools \
    samba-server \
    samba-client \
    openssl; \
    else \
    # Install runtime dependencies for compiled Samba \
    apk add --no-cache \
    openssl \
    gnutls \
    talloc \
    tevent \
    tdb \
    popt \
    iniparser \
    libarchive \
    libbsd \
    openldap \
    libgcrypt \
    gpgme \
    acl \
    attr \
    libcap \
    jansson \
    json-c \
    krb5-libs \
    zlib \
    && mkdir -p /usr/local/samba \
    # Create symlinks for all Samba binaries \
    && if [ -d "/usr/local/samba/sbin" ]; then \
    for file in /usr/local/samba/sbin/*; do \
    [ -e "$file" ] && ln -sf "$file" /usr/sbin/"$(basename "$file")"; \
    done; \
    fi \
    && if [ -d "/usr/local/samba/bin" ]; then \
    for file in /usr/local/samba/bin/*; do \
    [ -e "$file" ] && ln -sf "$file" /usr/bin/"$(basename "$file")"; \
    done; \
    fi \
    # Add Samba to PATH \
    && echo "export PATH=\"/usr/local/samba/bin:/usr/local/samba/sbin:\$PATH\"" >> /etc/profile \
    # Create necessary runtime directories \
    && mkdir -p /var/lib/samba /var/log/samba /var/cache/samba /etc/samba/private; \
    fi

# Install runtime dependencies first (needed for shell operations below)
RUN apk add --no-cache \
    readline \
    dbus \
    exfatprogs \
    btrfs-progs \
    xfsprogs \
    udev \
    binutils \
    eudev \
    hwids-udev \
    device-mapper-udev \
    attr \
    e2fsprogs \
    util-linux \
    e2fsprogs-extra \
    curl \
    unzip \
    findmnt \
    ntfs-3g-progs \
    sysstat \
    hdparm \
    smartmontools \
    udisks2 \
    libcap \
    hd-idle \
    fuse3 \
    lsblk \
    socat \
    figlet \
    shadow \
    envsubst \
    ethtool \
    erofs-utils \
    squashfs-tools \
    f2fs-tools \
    #    gfs2-utils \
    nfs-utils \
    # reiserfsprogs \
    dosfstools \
    hfsprogs \
    ngtcp2 \
    xz \
    ngtcp2  \
    kmod \
    zfs \
    && apk upgrade --no-cache


# Install APFS support (not available for armv7)
# hadolint ignore=DL3018
RUN if [ "$BUILD_ARCH" != "armv7" ]; then \
    apk add --no-cache apfs-fuse \
    && ln -s /usr/sbin/apfs-fuse /usr/sbin/mount.apfs; \
    fi
# Install wsdd for WS-Discovery support
RUN wget -qO-  https://www.gershnik.com/alpine-repo/gershnik@hotmail.com-6643812b.rsa.pub \
    | tee /etc/apk/keys/gershnik@hotmail.com-6643812b.rsa.pub >/dev/null && \
    mkdir -p /etc/apk/repositories.d && \
    echo "https://www.gershnik.com/alpine-repo/main" \
    | tee /etc/apk/repositories.d/www.gershnik.com.list >/dev/null && \
    apk update && \
    apk add --no-cache wsdd-native

# Download and install Home Assistant CLI
RUN curl -fsSL -o /usr/bin/ha "https://github.com/home-assistant/cli/releases/download/${HA_CLI_VERSION}/ha_${BUILD_ARCH}" \
    && chmod a+x /usr/bin/ha

# Download and install smartmontools-sdk
RUN curl -fsSL -o /tmp/smartmontools-sdk.tar.gz \
        "https://github.com/dianlight/smartmontools-sdk/releases/download/v${SMARTMONTOOLS_SDK_VERSION}/libsmartmon-${SMARTMONTOOLS_SDK_VERSION}-linux-${BUILD_ARCH}-musl.tar.gz" \
    && tar -xzf /tmp/smartmontools-sdk.tar.gz -C /usr/local \
    && rm -f /tmp/smartmontools-sdk.tar.gz \
    && printf '%s\n' \
        'export LIBRARY_PATH="/usr/local/lib${LIBRARY_PATH:+:$LIBRARY_PATH}"' \
        'export CPATH="/usr/local/include${CPATH:+:$CPATH}"' \
        > /etc/profile.d/smartmontools-sdk.sh

# Download and install SRAT
RUN SRAT_ARCH_SUFFIX="${BUILD_ARCH}"; \
    if [ "${BUILD_ARCH}" = "amd64" ]; then \
    SRAT_ARCH_SUFFIX="x86_64"; \
    fi; \
    curl -fsSL -o /tmp/srat.zip "https://github.com/dianlight/srat/releases/download/${SRAT_VERSION}/srat_${SRAT_ARCH_SUFFIX}.zip" \
    && unzip -o /tmp/srat.zip -d /usr/local/bin/ \
    && if [ ! -f /usr/local/bin/srat-server ] || [ ! -f /usr/local/bin/srat-cli ]; then \
    echo "Error: srat-server or srat-cli not found after unzip"; exit 1; \
    fi \
    && chmod a+x /usr/local/bin/srat* \
    && rm -f /tmp/srat.zip

# Initialize Samba configuration files
# /etc/samba/smbusers is a dummy placeholder: the Samba config references it as
# `username map` and SRAT regenerates it at runtime (see server_process_service.go).
# Touching it here avoids "can't open username map /etc/samba/smbusers" at startup.
RUN mkdir -p /var/lib/samba \
    && touch \
    /etc/samba/lmhosts \
    /etc/samba/smbusers \
    /var/lib/samba/account_policy.tdb \
    /var/lib/samba/registry.tdb \
    /var/lib/samba/winbindd_idmap.tdb

# Copy data
COPY rootfs /

# Set executable permissions on s6-overlay scripts
RUN find /etc/s6-overlay -type f -exec chmod a+x {} +

# Never bake bashio API caches into the image: a cached ingress port or options
# response would make s6 scripts ignore the live Supervisor values at startup.
RUN rm -rf /tmp/.bashio

HEALTHCHECK --interval=30s --timeout=5s --start-period=5m --retries=3 \
    CMD smbcontrol smbd ping || exit 1

# Labels
LABEL \
    io.hass.name="${BUILD_NAME}" \
    io.hass.description="${BUILD_DESCRIPTION}" \
    io.hass.arch="${BUILD_ARCH}" \
    io.hass.type="addon" \
    io.hass.version=${BUILD_VERSION} \
    maintainer="Lucio Tarantino <@dianlight>" \
    org.opencontainers.image.title="${BUILD_NAME}" \
    org.opencontainers.image.description="${BUILD_DESCRIPTION}" \
    org.opencontainers.image.vendor="Home Assistant Dianlight Add-ons" \
    org.opencontainers.image.authors="Lucio Tarantino <@dianlight>" \
    org.opencontainers.image.licenses="MIT" \
    org.opencontainers.image.url="https://github.com/dianlight/hassio-addons" \
    org.opencontainers.image.source="https://github.com/${BUILD_REPOSITORY}" \
    org.opencontainers.image.documentation="https://github.com/${BUILD_REPOSITORY}/blob/main/README.md" \
    org.opencontainers.image.created=${BUILD_DATE} \
    org.opencontainers.image.revision=${BUILD_REF} \
    org.opencontainers.image.version=${BUILD_VERSION}
