#!/bin/bash -ex

# bbb-presentation-video: renders the presentation area for the "video" recording
# format (bbb-playback-video). Built from the upstream tag with its own debian/
# directory. Keep TAG in sync with bbb-presentation-video.placeholder.sh, which
# fetches the package upstream builds for Ubuntu 22.04.

TAG=5.1.0-rc.5
COMMIT=20635ac17dd6137e68afb39a1ff893bbfaf38c13

/mnt/build/build-python-deb.sh \
  https://github.com/bigbluebutton/bbb-presentation-video.git "$TAG" "$COMMIT" \
  python3 python3-setuptools python3-setuptools-scm
