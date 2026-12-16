#!/bin/bash -ex
# Builds a Python project that carries its own debian/ directory, from a pinned tag.
#
#   build-python-deb.sh <git url> <tag> <commit> <build dependency>...
#
# Runs inside the build container, called by the package's build.sh from its build
# directory; the .deb ends up there, where setup-inside-docker.sh picks it up.
# The version is the tag in Debian notation (5.1.0-rc.5 -> 5.1.0~rc5) plus
# VERSION_SUFFIX, independent of the BigBlueButton version.

URL="$1"; TAG="$2"; COMMIT="$3"; shift 3

apt-get update
apt-get install -y --no-install-recommends debhelper devscripts dh-python "$@"

rm -rf src ./*.deb ./*.buildinfo ./*.changes
git -c advice.detachedHead=false clone --depth 1 --branch "$TAG" "$URL" src

# a tag can be moved, the commit cannot
test "$(git -C src rev-parse HEAD)" = "$COMMIT"

cd src
# same conversion as upstream's dch_version.sh: "-" -> "~", "rc.5" -> "rc5"
DEB_VERSION="$(sed -E 's/-/~/g; s/(alpha|beta|rc)\./\1/g' <<< "$TAG")${VERSION_SUFFIX:-}"
rm -rf .github
DEBFULLNAME="BigBlueButton" DEBEMAIL="ffdixon@bigbluebutton.org" \
  dch --newversion "$DEB_VERSION" --force-bad-version --force-distribution \
  --distribution "${DISTRO:-unstable}" "Automatic build of tag $TAG ($COMMIT)"
dpkg-buildpackage -b --no-sign
