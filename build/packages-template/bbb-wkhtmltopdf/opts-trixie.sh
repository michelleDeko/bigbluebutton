#!/bin/bash

. ./opts-global.sh

OPTS="$OPTS -t deb -d ca-certificates,fontconfig,libc6,libfreetype6,libjpeg62-turbo,libpng16-16t64,libssl3t64,libstdc++6,libx11-6,libxcb1,libxext6,libxrender1,xfonts-75dpi,xfonts-base,zlib1g --provides wkhtmltopdf --conflicts wkhtmltopdf --replaces wkhtmltopdf --conflicts wkhtmltox"
