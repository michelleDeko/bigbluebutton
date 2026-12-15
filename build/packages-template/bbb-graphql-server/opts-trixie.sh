#!/bin/bash

. ./opts-global.sh

OPTS="$OPTS -d postgresql-17,gnupg2,curl,apt-transport-https,ca-certificates,libgmp10,libkrb5-3,libpq5,libnuma1,libodbc2,libltdl7,unixodbc-dev,libstdc++6,libgcc-s1 -t deb"
