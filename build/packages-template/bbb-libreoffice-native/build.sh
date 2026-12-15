#!/bin/bash -ex

# bbb-libreoffice-native: presentation conversion with the LibreOffice packages of
# the distribution, sandboxed with bubblewrap, instead of a LibreOffice Docker image.
# It installs the same /usr/share/bbb-libreoffice-conversion/convert*.sh entry points
# that bbb-web calls, so it replaces bbb-libreoffice-docker one to one.

TARGET=`basename $(pwd)`

PACKAGE=$(echo $TARGET | cut -d'_' -f1)
VERSION=$(echo $TARGET | cut -d'_' -f2)
DISTRO=$(echo $TARGET | cut -d'_' -f3)

DIRS="/usr/share/bbb-libreoffice /usr/share/bbb-libreoffice-conversion"
for dir in $DIRS; do
  mkdir -p staging$dir
  DIRECTORIES="$DIRECTORIES --directories $dir"
done

# convert-local.sh (and convert-cool.sh, which bbb-web may be configured to use)
install -m 0755 native/convert-local.sh staging/usr/share/bbb-libreoffice-conversion/convert-local.sh
install -m 0755 native/convert-local.sh staging/usr/share/bbb-libreoffice-conversion/convert-cool.sh
install -m 0755 assets/convert-remote.sh staging/usr/share/bbb-libreoffice-conversion/convert-remote.sh

# Speaker notes: the upstream script plus the native wrapper, mounted read-only into the sandbox
mkdir -p staging/usr/share/bbb-libreoffice/speaker-notes
install -m 0644 speaker-notes/speaker-notes.py speaker-notes/convert-with-speaker-notes.sh \
  native/convert-with-speaker-notes-native.sh staging/usr/share/bbb-libreoffice/speaker-notes/

mkdir -p staging/etc/default
cat > staging/etc/default/bbb-libreoffice-native <<'HERE'
# Settings for /usr/share/bbb-libreoffice-conversion/convert-local.sh (bbb-libreoffice-native)

# Address space limit for one LibreOffice conversion, in KiB (default 3 GiB)
#SOFFICE_MAX_AS_KB=3145728
HERE

. ./opts-$DISTRO.sh

fpm -s dir -C ./staging -n $PACKAGE \
    --version $VERSION --epoch $EPOCH \
    --after-install after-install.sh \
    --after-remove after-remove.sh \
    --config-files /etc/default/bbb-libreoffice-native \
    --description "BigBlueButton presentation conversion with native LibreOffice in a bubblewrap sandbox" \
    $DIRECTORIES \
    $OPTS
