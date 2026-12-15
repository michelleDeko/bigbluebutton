#!/bin/bash -ex

PACKAGE_TO_BUILD="$1"
if [ -z "$PACKAGE_TO_BUILD" ]; then
    set +x
    echo "please provide a package name as first parameter, e.g."
    echo "build/setup.sh bbb-freeswitch-core"
    exit 1
fi

cd "$(dirname "$0")"
cd ..

mkdir -p artifacts

# DISTRO selects the target release (noble or trixie). BBB_BUILD_IMAGE overrides the
# build image; for trixie it defaults to the image built from build/trixie/Dockerfile.
DISTRO="${DISTRO:-noble}"
if [ -n "$BBB_BUILD_IMAGE" ]; then
    DOCKER_IMAGE="$BBB_BUILD_IMAGE"
elif [ "$DISTRO" = "trixie" ]; then
    DOCKER_IMAGE="bbb-build-trixie:latest"
else
    DOCKER_IMAGE=$(python3 -c 'import yaml; print(yaml.load(open("./.gitlab-ci.yml"), Loader=yaml.SafeLoader)["default"]["image"])')
fi

# sudo only when not already root (Debian servers often have no sudo at all)
SUDO=""
if [ "$(id -u)" != 0 ]; then
    SUDO=sudo
fi

LOCAL_BUILD=1
if [ "$LOCAL_BUILD" != 1 ] ; then
    GIT_REV="${CI_COMMIT_SHA:0:10}"
else
    GIT_REV=$(git rev-parse HEAD)
    GIT_REV="local-build-${GIT_REV:0:10}"
fi
COMMIT_DATE="$(git log -n1 --pretty='format:%cd' --date=format:'%Y%m%dT%H%M%S')"

# FORCE_GIT_REV and FORCE_COMMIT_DATE are useful for Github Actions be able to cache previous packages
# It sets FORCE_GIT_REV=0 and FORCE_COMMIT_DATE=0 in order to keep the same package version always
if [ ! -z "$FORCE_GIT_REV" ]; then
    GIT_REV=$FORCE_GIT_REV
fi
if [ ! -z "$FORCE_COMMIT_DATE" ]; then
    COMMIT_DATE=$FORCE_COMMIT_DATE
fi

# Arrange to write the docker container ID to a temp file, then create
# the container and start it attached (without stdin), so the build's
# exit code is returned even when it finishes quickly, and so we can
# catch CTRL-C in this script and kill the container if so. If the
# attach returns while the container is still running (a signal cut it
# short), kill the container and fail instead of reporting success.

DOCKER_CONTAINER_ID_FILE=$(mktemp)
rm $DOCKER_CONTAINER_ID_FILE

kill_docker() {
   if [[ -r $DOCKER_CONTAINER_ID_FILE ]]; then
      $SUDO docker rm -f $(cat $DOCKER_CONTAINER_ID_FILE)
   fi
   tput cnorm
   exit 1
}

trap 'kill_docker' SIGINT SIGTERM
trap '$SUDO rm -f "$DOCKER_CONTAINER_ID_FILE"' EXIT

# Try to pull Docker Image 5 times (to bypass "toomanyrequests: You have reached your pull rate limit." error)
retry_count=0
max_retries=5
retry_wait=300  # wait time in seconds (5 minutes)

while [[ $retry_count -lt $max_retries ]]; do
    if $SUDO docker image inspect "$DOCKER_IMAGE" >/dev/null 2>&1 && [[ "$DOCKER_IMAGE" != */* ]]; then
        echo "Using local Docker image $DOCKER_IMAGE."
        break
    elif $SUDO docker pull "$DOCKER_IMAGE" || false; then
        echo "Docker image pulled successfully."
        break
    else
        echo "Failed to pull Docker image, attempt $((retry_count+1))/$max_retries."
        retry_count=$((retry_count+1))
        if [[ $retry_count -lt $max_retries ]]; then
            echo "Waiting for $retry_wait seconds before retrying..."
            sleep $retry_wait
        else
            echo "Exceeded maximum retry attempts. Exiting."
            exit 1
        fi
    fi
done


# -v "$CACHE_DIR/dev":/root/dev
# BBB_BUILD_DOCKER_OPTS: extra options for the build container, e.g. to keep a
# shared machine responsive: "--cpuset-cpus=32-47 --cpu-shares=256"
# (with --cpuset-cpus, nproc and so make -j inside the container follow the limit)
# shellcheck disable=SC2086
$SUDO docker create --rm --cidfile $DOCKER_CONTAINER_ID_FILE $BBB_BUILD_DOCKER_OPTS \
        --env GIT_REV=$GIT_REV --env COMMIT_DATE=$COMMIT_DATE --env LOCAL_BUILD=$LOCAL_BUILD \
        --env DISTRO=$DISTRO --env BUILD_TYPE=$BUILD_TYPE --env BUILD_NUMBER=$BUILD_NUMBER \
        --env VERSION_SUFFIX=$VERSION_SUFFIX --env DEBS_DIR=$DEBS_DIR \
        --env NODE_OPTIONS="$NODE_OPTIONS" \
        --mount type=bind,src="$PWD",dst=/mnt \
        --mount type=bind,src="${PWD}/artifacts,dst=/artifacts" \
        -t "$DOCKER_IMAGE" /mnt/build/setup-inside-docker.sh "$PACKAGE_TO_BUILD"

#        -v "$CACHE_DIR/$DISTRO/.gradle:/root/.gradle" \
#        -v "$CACHE_DIR/$DISTRO/.grails:/root/.grails" \
#        -v "$CACHE_DIR/$DISTRO/.ivy2:/root/.ivy2" \
#        -v "$CACHE_DIR/$DISTRO/.m2:/root/.m2" \
#        -v "$TMP/$TARGET:$TMP/$TARGET"  \

$SUDO docker start --attach $($SUDO cat $DOCKER_CONTAINER_ID_FILE) < /dev/null
$SUDO docker kill $($SUDO cat $DOCKER_CONTAINER_ID_FILE) 2> /dev/null && exit 1

find artifacts
