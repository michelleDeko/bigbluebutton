# Build image for BigBlueButton packages targeting Debian 13 (trixie).
#
# It mirrors the toolchain of the upstream Ubuntu 24.04 image
# (bigbluebutton/bbb-build:v4.0.x-release--*) on a debian:trixie base, so
# build/setup-inside-docker.sh and the package build.sh scripts run unchanged.
#
#   docker build -t bbb-build-trixie build/trixie
#
# build/trixie/build-all.sh builds this image by itself.

FROM debian:trixie

LABEL org.opencontainers.image.description="BigBlueButton package build environment for Debian 13 (trixie)"

ENV DEBIAN_FRONTEND=noninteractive
ENV GO_VERSION=1.27.4
ENV NODE_VERSION=24.22.3
ENV SBT_VERSION=1.10.7
ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
ENV GOPATH=/tools/go
ENV PATH=/go/bin:/tools/sbt/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

RUN printf 'path-exclude=/usr/share/doc/*\npath-include=/usr/share/doc/*/copyright\npath-exclude=/usr/share/man/*\npath-exclude=/usr/share/info/*\npath-exclude=/usr/share/locale/*\npath-exclude=/usr/share/lintian/*\n' \
      > /etc/dpkg/dpkg.cfg.d/01-nodoc \
  && mkdir -p /usr/share/man/man1 /usr/share/man/man3 /usr/share/man/man5 /usr/share/man/man7 /usr/share/man/man8

# Same package set as the upstream noble image. Debian names where they differ:
# none of the -dev packages below changed names between noble and trixie.
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    apt-utils autoconf automake build-essential bzip2 ca-certificates cmake curl \
    equivs fakeroot gawk git gnupg jq libtool libtool-bin lsb-release make \
    moreutils openjdk-21-jdk-headless openssl patch pkg-config python3 \
    python3-pip python3-yaml ruby ruby-bundler ruby-dev unzip wget xz-utils yasm \
    libsystemd-dev libcurl4-openssl-dev libedit-dev libexpat1-dev libjpeg-dev \
    libldns-dev liblua5.4-dev libminiupnpc-dev libnatpmp-dev libncurses-dev \
    libopus-dev libopusenc-dev libopusfile-dev libpcre2-dev libsndfile1-dev \
    libspeex-dev libspeexdsp-dev libsctp-dev libsqlite3-dev libsrtp2-dev \
    libssl-dev libtiff-dev systemd-dev uuid-dev zlib1g-dev \
    libevent-dev libsoxr-dev \
  && gem install fpm --no-document \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*.deb /root/.cache /root/.local/share/gem

RUN curl -fsSL -o /tmp/node.tar.xz https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.xz \
  && tar -xJf /tmp/node.tar.xz -C /usr/local --strip-components=1 --no-same-owner \
       --exclude=CHANGELOG.md --exclude=README.md --exclude=LICENSE \
  && rm -rf /tmp/node.tar.xz /usr/local/include/node /usr/local/share/doc /usr/local/share/man \
  && node --version && npm --version

RUN curl -fsSL -o /tmp/go.tar.gz https://dl.google.com/go/go${GO_VERSION}.linux-amd64.tar.gz \
  && tar -xzf /tmp/go.tar.gz -C / \
  && rm -rf /tmp/go.tar.gz /go/test /go/doc /go/misc /go/api \
  && ln -s /go/bin/go /usr/bin/go \
  && go version

RUN mkdir -p /tools \
  && curl -fsSL -o /tmp/sbt.zip https://github.com/sbt/sbt/releases/download/v${SBT_VERSION}/sbt-${SBT_VERSION}.zip \
  && unzip -q /tmp/sbt.zip -d /tools \
  && rm -rf /tmp/sbt.zip /tools/sbt/lib/local-preloaded \
  && test -x /tools/sbt/bin/sbt

# GCC 14 (Debian 13) turns implicit function declarations, int conversions and
# incompatible pointer types into errors; GCC 13 on noble only warns. Several C
# sources BigBlueButton builds (mkclean, FreeSWITCH and its libraries) still rely
# on that. -fpermissive brings the GCC 13 behaviour back for every C build here.
RUN for c in gcc cc x86_64-linux-gnu-gcc; do \
      printf '#!/bin/sh\nexec /usr/bin/%s -fpermissive "$@"\n' "$c" > /usr/local/bin/$c; \
      chmod 0755 /usr/local/bin/$c; \
    done \
  && echo 'int main(void){return f();} int f(void){return 0;}' > /tmp/t.c \
  && gcc -o /tmp/t /tmp/t.c && rm -f /tmp/t /tmp/t.c
