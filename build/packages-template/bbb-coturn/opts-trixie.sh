#!/bin/bash

. ./opts-global.sh

# Same shared libraries as on noble; trixie went through the same t64 transition.
OPTS="$OPTS -t deb -d libssl3t64 -d libevent-core-2.1-7t64 -d libevent-extra-2.1-7t64 -d libevent-openssl-2.1-7t64 -d libevent-pthreads-2.1-7t64 -d libsystemd0"
