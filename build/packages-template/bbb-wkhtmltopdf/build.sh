#!/bin/bash -ex

# bbb-wkhtmltopdf: wkhtmltopdf for bbb-shared-notes-server (PDF export of shared notes).
# Debian 13 no longer ships wkhtmltopdf (QtWebKit was removed). This repackages the
# upstream build (patched Qt, wkhtmltopdf/packaging release) and installs the binaries
# under /usr/bin: bbb-shared-notes-conversion@.service hides /usr/local in its sandbox.

TARGET=$(basename "$(pwd)")
PACKAGE=$(echo "$TARGET" | cut -d'_' -f1)
VERSION=$(echo "$TARGET" | cut -d'_' -f2)
DISTRO=$(echo "$TARGET" | cut -d'_' -f3)

WK_VERSION=0.12.6.1-3
WK_DEB="wkhtmltox_${WK_VERSION}.bookworm_amd64.deb"

rm -rf staging extracted
mkdir -p staging/usr/bin staging/usr/share/doc/bbb-wkhtmltopdf

# downloaded into a subdirectory: setup-inside-docker.sh publishes every *.deb of
# the build directory, and the upstream package must not end up in the repository
mkdir -p download
if [ ! -f "download/$WK_DEB" ]; then
  curl -fsSL --retry 5 -o "download/$WK_DEB" "https://github.com/wkhtmltopdf/packaging/releases/download/${WK_VERSION}/${WK_DEB}"
fi
(cd download && sha256sum -c ../wkhtmltox.sha256sum)

dpkg-deb -x "download/$WK_DEB" extracted
install -m 0755 extracted/usr/local/bin/wkhtmltopdf staging/usr/bin/wkhtmltopdf
install -m 0755 extracted/usr/local/bin/wkhtmltoimage staging/usr/bin/wkhtmltoimage
cat > staging/usr/share/doc/bbb-wkhtmltopdf/copyright <<'HERE'
wkhtmltopdf and wkhtmltoimage, repackaged unmodified from
https://github.com/wkhtmltopdf/packaging/releases (wkhtmltox 0.12.6.1-3, bookworm build).
License: LGPL-3.0-or-later. Source: https://github.com/wkhtmltopdf/wkhtmltopdf
HERE

. ./opts-$DISTRO.sh

fpm -s dir -C ./staging -n $PACKAGE \
    --version $VERSION --epoch $EPOCH \
    --description "wkhtmltopdf ${WK_VERSION} (patched Qt) for BigBlueButton shared notes PDF export" \
    $OPTS
