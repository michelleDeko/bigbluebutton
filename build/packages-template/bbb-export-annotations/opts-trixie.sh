#!/bin/bash

. ./opts-global.sh

# Node.js comes from NodeSource (node_24.x, "nodistro"), whose nodejs package
# bundles npm, so there is no separate npm dependency on trixie.
OPTS="$OPTS -t deb -d nodejs,bbb-apps-akka,bbb-web,cairosvg,ghostscript"
