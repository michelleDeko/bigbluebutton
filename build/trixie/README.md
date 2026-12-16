# BigBlueButton 4.0 packages for Debian 13 (trixie)

This branch builds every BigBlueButton package natively for Debian 13. The
packages install and run without Docker. Docker is only used on the build
machine, as the upstream build does.

## Build

```bash
git clone -b debian13-trixie https://github.com/michelleDeko/bigbluebutton.git
cd bigbluebutton
build/trixie/build-all.sh                  # everything, a few hours on 2 cores
build/trixie/build-all.sh bbb-web bbb-html5   # single packages; the repository is refreshed
```

Output:

| Path | Content |
| --- | --- |
| `artifacts/*.deb` | the packages, version `2:4.0.8+deb13` |
| `artifacts/logs/<package>.log` | one build log per package |
| `artifacts/repo/` | APT repository, suite `bigbluebutton-trixie`, component `main` |

`REPO_GPG_KEY=<key id>` signs the repository. Without it the repository is
unsigned and has to be added with `[trusted=yes]`.

On a shared build machine, `BBB_BUILD_DOCKER_OPTS="--cpuset-cpus=32-47 --cpu-shares=256"`
keeps the build to 16 cores at low priority.

### Publish to a Forgejo (or Gitea) package registry

```bash
echo '<token with write:package>' > .forgejo-token && chmod 600 .forgejo-token   # git ignores it
FORGEJO_URL=https://forgejo.example.org FORGEJO_OWNER=<user or org> build/trixie/publish-forgejo.sh
```

Forgejo signs the repository itself. Servers use
`deb [signed-by=…] <FORGEJO_URL>/api/packages/<owner>/debian bigbluebutton-trixie main`
with the key from `<FORGEJO_URL>/api/packages/<owner>/debian/repository.key`.
Versions that are already in the registry are skipped.

The build image (`build/trixie/Dockerfile`) is `debian:trixie` with the
toolchain of the upstream noble image: Node.js 24, Go, sbt, OpenJDK 21 and fpm.

## Install

```bash
# Node.js 24 (Debian 13 ships 20)
curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_24.x nodistro main" > /etc/apt/sources.list.d/nodesource.list

# the packages
echo "deb [trusted=yes] file:/root/bigbluebutton/artifacts/repo bigbluebutton-trixie main" > /etc/apt/sources.list.d/bigbluebutton.list
apt update
apt install bigbluebutton bbb-html5
```

The TLS, haproxy and TURN setup of `bbb-install.sh` applies unchanged.
`bbb-install.sh` itself refuses to run on anything but Ubuntu 24.04.

On a host with more than one IPv4 address, write the address BigBlueButton
should use into `/etc/bigbluebutton/server-ip` **before** installing. Without
it, the maintainer scripts and `bbb-conf` take the first address of the
default route's interface.

## What differs from the noble packages

| Package | Change |
| --- | --- |
| all | `opts-trixie.sh` with Debian 13 package names: t64 libraries, `libcurl4t64`, `libldns3t64`, `libminiupnpc18`, `libpcre2-8-0`, `postgresql-17`, `libmagickcore-7.q16-10-extra`, `poppler-utils` instead of `xpdf-utils`, `git` instead of `git-core`, no separate `npm` (NodeSource's `nodejs` includes it) |
| build image | GCC 14 makes some old C idioms errors; the image builds C with `-fpermissive`, as GCC 13 on noble does by default (mkclean, FreeSWITCH and its libraries) |
| `bbb-libreoffice-native` (new) | Replaces `bbb-libreoffice-docker`. It converts with Debian's LibreOffice in a bubblewrap sandbox (no network, read-only system, private `/tmp`, address-space limit), with the same `convert*.sh` entry points. Speaker notes use the system `python3-uno` |
| `bbb-wkhtmltopdf` (new) | Debian 13 has no wkhtmltopdf. This is the upstream 0.12.6.1-3 build, under `/usr/bin` so the shared notes conversion sandbox sees it |
| `bbb-graphql-server` | Uses the noble Hasura build, which links only libraries Debian 13 has as well. Config goes to `/etc/postgresql/17/main/conf.d` |
| `bbb-record-core` | ImageMagick 7 policy path |
| `bbb-freeswitch-core` | `freeswitch.service.trixie` (same unit) |
| `bbb-conf`, maintainer scripts | Work without `/etc/lsb-release`; `/etc/bigbluebutton/server-ip` pins the server address |
| `bigbluebutton` | Depends on `bbb-libreoffice-native` instead of `bbb-libreoffice-docker` |
| `bbb-presentation-video`, `python3-perfect-freehand` | Upstream only publishes builds for Ubuntu 22.04. `build/build-python-deb.sh` builds both from the upstream tags (pinned by commit) with their own `debian/` directory. Their versions follow upstream, e.g. `5.1.0~rc5+deb13` |

With these, every package of `ubuntu.bigbluebutton.org/noble-400` has a Debian 13
counterpart; only `bbb-libreoffice-docker` is replaced instead of rebuilt.

### Video recordings

`apt install bbb-playback-video` adds the `video` recording format (one MP4 per
recording). As upstream, installing it does not switch it on: add
`process:video` and `publish:video` to `steps:` in
`/etc/bigbluebutton/recording/recording.yml` (see "Enable additional recording
formats" in `docs/docs/administration/customize.md`) and restart
`bbb-rap-resque-worker`.
