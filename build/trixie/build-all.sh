#!/bin/bash
# Builds every BigBlueButton package for Debian 13 (trixie) and turns the result into
# an APT repository.
#
#   build/trixie/build-all.sh                 # all packages
#   build/trixie/build-all.sh bbb-web bbb-html5   # only these (repository is refreshed)
#   REPO_ONLY=1 build/trixie/build-all.sh     # only (re)create the repository
#
# Needs Docker on the build machine (only for building; the packages themselves run
# natively). Output:
#   artifacts/*.deb                 the packages
#   artifacts/logs/<package>.log    one build log per package
#   artifacts/repo/                 APT repository (suite "bigbluebutton-trixie", component "main")
#
# Environment:
#   BUILD_NUMBER       package build number (default 1)
#   VERSION_SUFFIX     appended to the BBB version (default "+deb13"), e.g. 2:4.0.8+deb13
#   REPO_GPG_KEY       GPG key id to sign the repository with (optional; unsigned otherwise)
#   SKIP_IMAGE_BUILD   1 to reuse an existing bbb-build-trixie image
#   KEEP_GOING         0 to stop at the first failed package (default 1: build the rest)
#   BBB_BUILD_DOCKER_OPTS  extra docker options for the build containers, e.g.
#                      "--cpuset-cpus=32-47 --cpu-shares=256" on a shared machine
#   NODE_HEAP_MB       V8 heap for the Node.js builds (default 4096). Node sizes its heap
#                      from the machine's memory; on 4 GB the webpack build of bbb-html5
#                      runs out at ~1.9 GB. Swap has to cover what RAM does not.

set -u
cd "$(dirname "$0")/../.."
ROOT="$PWD"

export DISTRO=trixie
export BUILD_TYPE=release
export BUILD_NUMBER="${BUILD_NUMBER:-1}"
export VERSION_SUFFIX="${VERSION_SUFFIX-+deb13}"
KEEP_GOING="${KEEP_GOING:-1}"
export NODE_OPTIONS="${NODE_OPTIONS:---max-old-space-size=${NODE_HEAP_MB:-4096}}"

# Build order: dependencies of the meta package first, bigbluebutton last (it reads
# the versions of the other .debs from artifacts/).
ALL_PACKAGES="
bbb-yq-go
bbb-mkclean
bbb-wkhtmltopdf
bbb-freeswitch-sounds
bbb-freeswitch-core
bbb-coturn
bbb-livekit
bbb-webrtc-recorder
bbb-record-core
bbb-playback
bbb-playback-presentation
bbb-playback-presentation-legacy
bbb-playback-notes
bbb-playback-podcast
bbb-playback-screenshare
python3-perfect-freehand
bbb-presentation-video
bbb-playback-video
bbb-libreoffice-native
bbb-graphql-server
bbb-graphql-middleware
bbb-graphql-actions
bbb-shared-notes-server
bbb-apps-akka
bbb-fsesl-akka
bbb-web
bbb-export-annotations
bbb-webrtc-sfu
bbb-html5
bbb-learning-dashboard
bbb-webhooks
bbb-transcription-controller
bbb-config
bigbluebutton
"

if [ $# -gt 0 ]; then
  PACKAGES="$*"
else
  PACKAGES="$ALL_PACKAGES"
fi

mkdir -p artifacts/logs

log() { echo "[build-all $(date +%H:%M:%S)] $*"; }

if [ "${REPO_ONLY:-0}" != 1 ]; then
  if [ "${SKIP_IMAGE_BUILD:-0}" != 1 ]; then
    log "building image bbb-build-trixie"
    docker build -t bbb-build-trixie:latest build/trixie || exit 1
  fi

  # External sources (freeswitch, bbb-webrtc-sfu, ...), fetched inside the build image
  # so the host needs nothing but Docker.
  MISSING=0
  for dep in bbb-webhooks bbb-webrtc-sfu bbb-webrtc-recorder freeswitch bbb-playback bbb-transcription-controller hasura-graphql-engine; do
    [ -d "$dep" ] || MISSING=1
  done
  if [ "$MISSING" = 1 ]; then
    log "fetching external dependencies"
    docker run --rm -v "$ROOT":/mnt -w /mnt bbb-build-trixie:latest \
      bash -c 'git config --global --add safe.directory "*"; build/get_external_dependencies.sh' \
      > artifacts/logs/external-dependencies.log 2>&1 || { log "fetching external dependencies failed, see artifacts/logs/external-dependencies.log"; exit 1; }
  fi

  FAILED=""
  for pkg in $PACKAGES; do
    # an older .deb of the same package would be picked up by the meta package and the repo
    find artifacts -maxdepth 1 -name "${pkg}_*.deb" -delete
    log "building $pkg"
    start=$(date +%s)
    if [ "$pkg" = bigbluebutton ]; then
      export DEBS_DIR=/artifacts
    fi
    if ./build/setup.sh "$pkg" > "artifacts/logs/$pkg.log" 2>&1; then
      log "  ok   $pkg ($(( $(date +%s) - start ))s)"
    else
      log "  FAIL $pkg ($(( $(date +%s) - start ))s), see artifacts/logs/$pkg.log"
      FAILED="$FAILED $pkg"
      if [ "$KEEP_GOING" != 1 ]; then
        break
      fi
    fi
    unset DEBS_DIR
    # build containers leave root-owned caches behind; keep the disk from filling up
    docker container prune -f >/dev/null 2>&1 || true
  done
fi

log "creating APT repository in artifacts/repo"
REPO=artifacts/repo
SUITE=bigbluebutton-trixie
rm -rf "$REPO"
mkdir -p "$REPO/pool/main" "$REPO/dists/$SUITE/main/binary-amd64"
cp artifacts/*.deb "$REPO/pool/main/" 2>/dev/null
docker run --rm -v "$ROOT/$REPO":/repo -w /repo bbb-build-trixie:latest bash -c "
  set -e
  apt-ftparchive packages pool > dists/$SUITE/main/binary-amd64/Packages
  gzip -9kf dists/$SUITE/main/binary-amd64/Packages
  apt-ftparchive \
    -o APT::FTPArchive::Release::Origin=BigBlueButton-Debian \
    -o APT::FTPArchive::Release::Label=BigBlueButton-Debian \
    -o APT::FTPArchive::Release::Suite=$SUITE \
    -o APT::FTPArchive::Release::Codename=$SUITE \
    -o APT::FTPArchive::Release::Architectures=amd64 \
    -o APT::FTPArchive::Release::Components=main \
    release dists/$SUITE > dists/$SUITE/Release
" || exit 1
if [ -n "${REPO_GPG_KEY:-}" ]; then
  gpg --batch --yes --default-key "$REPO_GPG_KEY" -abs -o "$REPO/dists/$SUITE/Release.gpg" "$REPO/dists/$SUITE/Release"
  gpg --batch --yes --default-key "$REPO_GPG_KEY" --clearsign -o "$REPO/dists/$SUITE/InRelease" "$REPO/dists/$SUITE/Release"
  gpg --armor --export "$REPO_GPG_KEY" > "$REPO/bigbluebutton-debian.asc"
fi
log "repository: $(ls "$REPO/pool/main" | wc -l) packages"

if [ -n "${FAILED:-}" ]; then
  log "failed packages:$FAILED"
  exit 1
fi
log "all done"
