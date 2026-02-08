FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive
ENV RUTORRENT_VERSION=5.2.10
ENV RTORRENT_VERSION=0.9.8

# ─── System packages ───────────────────────────────────────────────
RUN apt-get update && apt-get install -y --no-install-recommends \
    # Build tools
    build-essential automake libtool pkg-config checkinstall cmake \
    # rtorrent dependencies
    libsigc++-2.0-dev libcurl4-openssl-dev libssl-dev zlib1g-dev \
    libncurses5-dev libxmlrpc-core-c3-dev \
    # Apache + PHP
    apache2 apache2-utils libapache2-mod-php \
    php php-cli php-mbstring php-curl php-xml php-bcmath php-xmlrpc \
    # Media tools
    ffmpeg mediainfo unrar-free sox libsox-fmt-mp3 \
    # Utilities
    curl wget unzip git python3 python3-pip procps \
    # Tor + iptables (transparent proxy)
    tor iptables \
    && rm -rf /var/lib/apt/lists/*

# ─── Compile libtorrent ────────────────────────────────────────────
RUN cd /tmp && \
    wget -q https://github.com/rakshasa/libtorrent/archive/refs/tags/v0.13.8.tar.gz && \
    tar xzf v0.13.8.tar.gz && \
    cd libtorrent-0.13.8 && \
    ./autogen.sh && \
    ./configure --disable-debug && \
    make -j$(nproc) && \
    make install && \
    ldconfig && \
    rm -rf /tmp/libtorrent* /tmp/v0.13.8.tar.gz

# ─── Compile rtorrent ──────────────────────────────────────────────
RUN cd /tmp && \
    wget -q https://github.com/rakshasa/rtorrent/archive/refs/tags/v${RTORRENT_VERSION}.tar.gz && \
    tar xzf v${RTORRENT_VERSION}.tar.gz && \
    cd rtorrent-${RTORRENT_VERSION} && \
    ./autogen.sh && \
    ./configure --with-xmlrpc-c --disable-debug && \
    make -j$(nproc) && \
    make install && \
    ldconfig && \
    rm -rf /tmp/rtorrent* /tmp/v${RTORRENT_VERSION}.tar.gz

# ─── Install ruTorrent ─────────────────────────────────────────────
RUN cd /tmp && \
    wget -q https://github.com/Novik/ruTorrent/archive/refs/tags/v${RUTORRENT_VERSION}.tar.gz -O rutorrent.tar.gz && \
    tar xzf rutorrent.tar.gz && \
    mv ruTorrent-${RUTORRENT_VERSION} /var/www/rutorrent && \
    chown -R www-data:www-data /var/www/rutorrent && \
    chmod -R 775 /var/www/rutorrent && \
    rm -f /tmp/rutorrent.tar.gz

# ─── Install cloudscraper + nyx (Tor monitor) ────────────────────────
RUN pip3 install --break-system-packages cloudscraper nyx

# ─── Create users & groups ─────────────────────────────────────────
RUN groupadd -r rtorrent-common && \
    useradd -r -s /usr/sbin/nologin -g rtorrent-common rtorrent-daemon && \
    usermod -aG rtorrent-common www-data

# ─── Create rtorrent directories ───────────────────────────────────
RUN mkdir -p /srv/rtorrent/{.session,download,log,watch/load,watch/start} && \
    mkdir -p /run/rtorrent && \
    chown -R rtorrent-daemon:rtorrent-common /srv/rtorrent /run/rtorrent && \
    chmod -R 0770 /srv/rtorrent /run/rtorrent

# ─── Apache configuration ──────────────────────────────────────────
RUN a2enmod rewrite headers ssl proxy proxy_http && \
    a2dissite 000-default

COPY config/apache/rutorrent.conf /etc/apache2/sites-available/rutorrent.conf
RUN a2ensite rutorrent

# ─── ruTorrent config ──────────────────────────────────────────────
COPY config/rutorrent/config.php /var/www/rutorrent/conf/config.php
RUN chown www-data:www-data /var/www/rutorrent/conf/config.php

# ─── rtorrent config ───────────────────────────────────────────────
COPY config/rtorrent/.rtorrent.rc /srv/rtorrent/.rtorrent.rc
RUN chown rtorrent-daemon:rtorrent-common /srv/rtorrent/.rtorrent.rc

# ─── Tor config (local, 127.0.0.1) ────────────────────────────────
COPY config/tor/torrc /etc/tor/torrc

# ─── Entrypoint ────────────────────────────────────────────────────
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 80 6881-6889

ENTRYPOINT ["/entrypoint.sh"]
