#!/bin/bash -ex

# python3-perfect-freehand: needed by bbb-presentation-video. Built from the upstream
# tag with its own debian/ directory. Upstream only publishes a package built for
# Ubuntu 22.04; this one runs the upstream test suite against the Python of $DISTRO.

TAG=1.2.0
COMMIT=85385cd5e4f8141005878fa2da01495a7b20254c

/mnt/build/build-python-deb.sh \
  https://github.com/bigbluebutton/perfect-freehand-python.git "$TAG" "$COMMIT" \
  python3-all python3-setuptools python3-setuptools-scm python3-pytest python3-yaml
