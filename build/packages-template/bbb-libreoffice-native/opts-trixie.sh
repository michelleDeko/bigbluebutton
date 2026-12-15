#!/bin/bash

. ./opts-global.sh

# Replaces bbb-libreoffice-docker: same files, no Docker. Debian's LibreOffice has no
# bundled Python, so python3-uno is needed for the speaker notes.
OPTS="$OPTS -t deb -d bubblewrap,util-linux,coreutils,libreoffice-core-nogui,libreoffice-writer-nogui,libreoffice-calc-nogui,libreoffice-impress-nogui,libreoffice-draw-nogui,python3-uno,bbb-record-core,fonts-crosextra-carlito,fonts-crosextra-caladea,fonts-noto,fonts-noto-cjk,fonts-liberation --provides bbb-libreoffice-docker --conflicts bbb-libreoffice-docker --replaces bbb-libreoffice-docker"
