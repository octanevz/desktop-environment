#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Clones the Alacritty source tree
# - Builds Alacritty from source inside an ubuntu:26.04 Docker container
# - Verifies the runtime dependencies installed by setup-00-packages.sh
# - Installs the binary, terminfo, desktop entry, icon, man pages and
#   the Zsh completions on the host
#
# Run this AFTER setup-00-packages.sh and setup-01-devtools.sh:
# - setup-00-packages.sh installs the libraries the binary needs at run time,
#   which this script verifies
# - setup-01-devtools.sh installs Docker, which the build runs in
#
# Builds the latest release, unless ALACRITTY_VERSION names another one. When
# another version is installed and works, it asks before it replaces that;
# UPDATE_ALACRITTY=1 or 0 answers beforehand. After a no, nothing is built. To
# move to a new release later, answer yes when update-all.sh offers it, or run
# this script with --force. Terminals that are already open keep running the
# old binary until they are restarted.
#
# Why build at all: the archive ships 0.16.1 and Alacritty publishes no Linux
# binaries. Why a container: the ~1.5 GB Rust toolchain is only needed to
# compile, so it lives in a Docker volume and never touches the host. Why
# ubuntu:26.04 rather than rust:latest: the binary links against glibc,
# fontconfig and freetype, and a binary built against a newer glibc than the
# host's will not start - building on the image that matches the target makes
# that question moot.
# =============================================================================

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

# The revision to build: a tag such as v0.17.0, or "master" for the development
# branch. That one is unversioned (it reports 0.18.0-dev), is not a release and
# not signed, can regress, and is rebuilt on every --force run because there is
# no version to compare against. Without it, the latest release is looked up
# below.
ALACRITTY_VERSION="${ALACRITTY_VERSION:-}"

# Build image - must match the target distribution, see the header.
BUILD_IMAGE="ubuntu:26.04"

# ALACRITTY_SRC, the source tree on the host, ALACRITTY_TARGET, the folder for
# the build output, and ALACRITTY_CACHE_VOLUME, the Docker volume with the
# toolchain, are set in common.sh. All three are mounted into the container.

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

# --force (or FORCE=1), parsed by setup_begin, also means: rebuild and
# reinstall even when the installed version already matches.
setup_begin "$@"
log_run "$@"
stop_at_failure
use_local_docker

# -----------------------------------------------------------------------------
# Check the prerequisites
# -----------------------------------------------------------------------------
step "Check what Alacritty needs"
log "Checking the prerequisites..."
need_from setup-00-packages curl git gpg
need_from setup-01-devtools docker

if ! docker info > /dev/null 2>&1; then
    echo "Cannot talk to the Docker daemon. Make sure it is running and that" >&2
    echo "you have logged out and back in since setup-01-devtools.sh added you" >&2
    echo "to the docker group." >&2
    exit 1
fi

# -----------------------------------------------------------------------------
# Verify the runtime dependencies
# -----------------------------------------------------------------------------
# The libraries the finished binary needs at run time are installed by
# setup-00-packages.sh, not here - this script only checks for them. Installing
# them here as well would blur the line this split exists to draw: the host
# gets runtime libraries, the container gets everything needed to compile.
#
# Their BUILD counterparts - libfreetype6-dev, libfontconfig1-dev,
# libxcb-xfixes0-dev, libxkbcommon-dev, scdoc and the Rust toolchain - are
# installed INSIDE the ubuntu:26.04 container further down and must never be
# hoisted onto the host. Keeping the ~1.5 GB toolchain and the -dev packages
# off the host is the whole point of building in a container; adding them to
# setup-00-packages.sh would defeat it. (build-essential, cmake, pkg-config
# and python3 are on the host as well, but for LazyVim's treesitter and
# friends - setup-00-packages.sh installs them in its own right, not for
# this build.)
ALACRITTY_RUNTIME_LIBS=(
    libfontconfig1
    libfreetype6
    libwayland-client0
    libxcb-xfixes0
    libxkbcommon0
    libxkbcommon-x11-0
)

log "Verifying the Alacritty runtime libraries..."
MISSING_LIBS=()
for pkg in "${ALACRITTY_RUNTIME_LIBS[@]}"; do
    if ! dpkg-query -W -f='${Status}' "$pkg" 2> /dev/null | grep -q "^install ok installed$"; then
        MISSING_LIBS+=("$pkg")
    fi
done

if [ "${#MISSING_LIBS[@]}" -gt 0 ]; then
    echo "Missing Alacritty runtime libraries: ${MISSING_LIBS[*]}" >&2
    echo "Run this first, it installs them:" >&2
    echo "  $SETUP_DIR/setup-00-packages.sh --force" >&2
    exit 1
fi

# desktop-file-install (desktop-file-utils) installs the desktop entry. It is
# an install-time helper rather than a runtime library, but it comes from
# setup-00-packages.sh all the same, because this script performs no apt
# installs on the host at all. tic, the other helper, is in ncurses-bin, which
# is Essential and cannot be missing.
need_from setup-00-packages desktop-file-install

# A no is an answer like a yes, so the script completes.
offer_alacritty
if [ -z "$ALACRITTY_VERSION" ] && [ "${UPDATE_ALACRITTY:-}" = "0" ] && [ -n "$(alacritty_version)" ]; then
    log "Alacritty stays at $(alacritty_version)."
    setup_end
    exit 0
fi

sudo_keepalive

# -----------------------------------------------------------------------------
# Check out the requested revision
# -----------------------------------------------------------------------------
# Both paths below - fresh clone and existing clone - have to end up at
# exactly $ALACRITTY_VERSION. An existing clone is left at whatever was built
# last time, so it is never enough to just reuse it: the requested revision is
# always fetched and checked out, which is what makes bumping the variable and
# re-running work.
#
# An existing clone is only reused when it is clean, and the checkout is
# NOT forced: a forced checkout discards every change to a tracked file and
# overwrites any untracked or ignored file that stands where a file of the
# target revision goes, so the tree is checked for edits to tracked files
# first, and git is left to refuse the checkout when an untracked file is in
# the way (--no-overwrite-ignore extends that refusal to ignored files).
# This script never leaves the tree dirty (the build output goes elsewhere, and
# the build runs cargo with --locked so it cannot rewrite Cargo.lock), so a
# dirty tree
# is somebody's edits: a home directory restored with an Alacritty checkout
# of its own at the default path, most likely. Those are refused rather than
# thrown away, with --force as much as without it - --force means rebuild,
# not discard. This is a build tree, not a place to work in; work in another
# checkout, or point ALACRITTY_SRC elsewhere.
if [ -z "$ALACRITTY_VERSION" ]; then
    ALACRITTY_VERSION="v$(github_latest alacritty/alacritty)"
fi
step "Check out Alacritty"
ALACRITTY_REPO="https://github.com/alacritty/alacritty.git"

# On its own, because a git status that fails has no output either.
CHANGES=""
if [ -d "$ALACRITTY_SRC/.git" ]; then
    CHANGES="$(git -C "$ALACRITTY_SRC" status --porcelain --untracked-files=no)"
fi
if [ ! -d "$ALACRITTY_SRC/.git" ]; then
    log "Cloning Alacritty $ALACRITTY_VERSION into $ALACRITTY_SRC..."
    clone_into "$ALACRITTY_SRC" "$ALACRITTY_REPO" --depth 1 --branch "$ALACRITTY_VERSION"
    if [ "$ALACRITTY_VERSION" != "master" ]; then
        verify_tag "$ALACRITTY_SRC" "$ALACRITTY_VERSION" chrisduerr kchibisov
    fi
elif [ -n "$CHANGES" ]; then
    # Above setup_invalidate: nothing has been touched, so the marker of an
    # earlier run stays true. Untracked files are not counted here: the
    # checkout below is not forced, so git itself refuses to overwrite one.
    echo "$ALACRITTY_SRC has uncommitted changes, which the checkout would discard." >&2
    echo "Commit or stash them, or set ALACRITTY_SRC to another directory. If they" >&2
    echo "are not yours, an earlier run was cut off: delete the directory then." >&2
    exit 1
elif [ "$ALACRITTY_VERSION" = "master" ]; then
    log "Fetching master into the existing checkout at $ALACRITTY_SRC..."
    git -C "$ALACRITTY_SRC" fetch --depth 1 origin master
    git -C "$ALACRITTY_SRC" checkout --no-overwrite-ignore FETCH_HEAD
else
    log "Fetching tag $ALACRITTY_VERSION into the existing checkout at $ALACRITTY_SRC..."
    if ! git -C "$ALACRITTY_SRC" fetch --depth 1 origin tag "$ALACRITTY_VERSION"; then
        echo "Could not fetch the tag $ALACRITTY_VERSION from $ALACRITTY_REPO." >&2
        echo "Either the network failed, or there is no such tag." >&2
        exit 1
    fi
    # The two maintainers who publish the releases.
    verify_tag "$ALACRITTY_SRC" "$ALACRITTY_VERSION" chrisduerr kchibisov
    git -C "$ALACRITTY_SRC" checkout --no-overwrite-ignore "refs/tags/$ALACRITTY_VERSION"
fi

# Reported as the requested revision plus the commit, because the repo also
# carries per-crate tags (alacritty_terminal_*) that "git describe" would
# pick up instead.
log "Source tree is at $ALACRITTY_VERSION ($(git -C "$ALACRITTY_SRC" rev-parse --short HEAD))."

# -----------------------------------------------------------------------------
# Stop here when the installed version already matches
# -----------------------------------------------------------------------------
# The build is gated on a version mismatch, not on alacritty merely being
# installed - otherwise bumping ALACRITTY_VERSION would be a no-op. When the
# versions match and everything the install steps write is in place, the
# script ends here: the install steps below read the build output from
# $ALACRITTY_TARGET, which clean-tmp.sh removes.
#
# That exit records completion too: the state directory may have been lost, or
# the binary put there by hand, and check-setup.sh would report the script as
# not completed. And it is every installed file that is checked, not the binary
# alone: one that was deleted since is put back. An update that died halfway is
# not taken for complete either, because the binary is installed last.
#
# "alacritty --version" prints "alacritty 0.17.0", while ALACRITTY_VERSION is
# a tag like "v0.17.0", so the leading "v" is stripped before comparing.
# master has no version to compare against and is always rebuilt.
WANTED_VERSION="${ALACRITTY_VERSION#v}"
INSTALLED_VERSION="$(alacritty_version)"

# Everything the install steps below write. The terminfo is checked through
# infocmp, which finds it wherever tic put it.
INSTALLED_FILES=(
    /usr/local/bin/alacritty
    /usr/share/pixmaps/Alacritty.svg
    /usr/local/share/applications/Alacritty.desktop
    /usr/local/share/man/man1/alacritty.1.gz
    /usr/local/share/man/man1/alacritty-msg.1.gz
    /usr/local/share/man/man5/alacritty.5.gz
    /usr/local/share/man/man5/alacritty-bindings.5.gz
    /usr/local/share/man/man7/alacritty-escapes.7.gz
    "$ZSH_COMPLETIONS/_alacritty"
)
MISSING_FILES=()
for file in "${INSTALLED_FILES[@]}"; do
    if [ ! -f "$file" ]; then
        MISSING_FILES+=("$file")
    fi
done
if ! infocmp alacritty > /dev/null 2>&1; then
    MISSING_FILES+=("the alacritty terminfo")
fi

if [ "$FORCE" = "1" ]; then
    log "FORCE is set - rebuilding $ALACRITTY_VERSION."
elif [ "$ALACRITTY_VERSION" = "master" ]; then
    log "Building master - it is unversioned, so it is always rebuilt."
elif [ -z "$INSTALLED_VERSION" ]; then
    log "There is no working Alacritty in /usr/local/bin yet."
elif [ "$INSTALLED_VERSION" != "$WANTED_VERSION" ]; then
    log "Installed Alacritty is $INSTALLED_VERSION, want $WANTED_VERSION - rebuilding."
elif [ "${#MISSING_FILES[@]}" -gt 0 ]; then
    log "Alacritty $WANTED_VERSION is installed, but an earlier run left it incomplete"
    log "(missing: ${MISSING_FILES[*]}) - rebuilding."
else
    log "Alacritty $WANTED_VERSION is already installed. Nothing to do."
    log "Rebuild and reinstall it anyway with: $0 --force"
    setup_end
    exit 0
fi

# -----------------------------------------------------------------------------
# Build inside an ubuntu:26.04 container
# -----------------------------------------------------------------------------
# Below the version check above, which exits 0 when the wanted version is
# already installed - that path changes nothing and records its own
# completion, so it must not lose the marker either.
setup_invalidate

step "Build Alacritty"
log "Building Alacritty $ALACRITTY_VERSION in a $BUILD_IMAGE container..."

docker volume create "$ALACRITTY_CACHE_VOLUME" > /dev/null

# Made here, or Docker would make it as root.
mkdir -p "$ALACRITTY_TARGET"

# The container runs as root because it has to apt install its build
# dependencies, so everything it writes into /target lands as root.
# HOST_UID/HOST_GID are passed in so the container hands the artifacts back
# to the invoking user before it exits.
docker run --rm -i \
    -e HOST_UID="$(id -u)" \
    -e HOST_GID="$(id -g)" \
    -e DEBIAN_FRONTEND=noninteractive \
    -e CARGO_HOME=/opt/rust/cargo \
    -e RUSTUP_HOME=/opt/rust/rustup \
    -e CARGO_TARGET_DIR=/target \
    -v "$ALACRITTY_SRC:/build" \
    -v "$ALACRITTY_TARGET:/target" \
    -v "$ALACRITTY_CACHE_VOLUME:/opt/rust" \
    -w /build \
    "$BUILD_IMAGE" bash -euo pipefail -s << 'CONTAINER_SCRIPT'

# Hand the build output back to the invoking user, also when the build fails:
# it is written as root, and the next build and you could not change it
# otherwise. A failure of the build keeps its exit code.
hand_back() {
    local status=$?
    if ! chown -R "$HOST_UID:$HOST_GID" /target; then
        echo "The build output still belongs to root." >&2
        [ "$status" -ne 0 ] || status=1
    fi
    exit "$status"
}
trap hand_back EXIT

# Build dependencies. scdoc is included because the man pages are generated
# from extra/man/*.scd, which keeps scdoc off the host as well.
apt update -y --error-on=any
apt install -y \
    build-essential \
    ca-certificates \
    cmake \
    curl \
    gzip \
    libfontconfig1-dev \
    libfreetype6-dev \
    libxcb-xfixes0-dev \
    libxkbcommon-dev \
    pkg-config \
    python3 \
    scdoc

# Install the Rust toolchain (minimal profile - no docs, no clippy).
# CARGO_HOME/RUSTUP_HOME point at the Docker volume, so this is downloaded
# once and reused by later runs.
if [ ! -x /opt/rust/cargo/bin/cargo ]; then
    # What the installer at sh.rustup.rs does, but it does not compare the
    # checksum. The options of curl are those of fetch in common.sh; without
    # --fail-early, only the last of the two files would count.
    rustup=https://static.rust-lang.org/rustup/dist/x86_64-unknown-linux-gnu/rustup-init
    mkdir /tmp/rustup
    curl -fsSL --fail-early --retry 3 --retry-all-errors --connect-timeout 20 \
        --speed-limit 1000 --speed-time 60 \
        -o /tmp/rustup/rustup-init "$rustup" -o /tmp/rustup/checksum "$rustup.sha256"
    echo "$(cut -d' ' -f1 /tmp/rustup/checksum)  /tmp/rustup/rustup-init" | sha256sum -c -
    chmod +x /tmp/rustup/rustup-init
    /tmp/rustup/rustup-init -y --no-modify-path --profile minimal --default-toolchain stable
else
    # Only the toolchain, whose checksum rustup always compares. For its own
    # update, it goes on without one when the file of the publisher is missing.
    # clean-tmp.sh removes the volume, and the next build installs the latest.
    /opt/rust/cargo/bin/rustup update --no-self-update stable
fi
export PATH="/opt/rust/cargo/bin:$PATH"

# --locked: build exactly the tag's Cargo.lock and fail rather than rewrite
# it, which is what lets the host side treat a dirty tree as somebody's edits.
cargo build --release --locked

# Generate the man pages next to the binary so the host side can install them.
mkdir -p /target/man
scdoc < extra/man/alacritty.1.scd          | gzip -c > /target/man/alacritty.1.gz
scdoc < extra/man/alacritty-msg.1.scd      | gzip -c > /target/man/alacritty-msg.1.gz
scdoc < extra/man/alacritty.5.scd          | gzip -c > /target/man/alacritty.5.gz
scdoc < extra/man/alacritty-bindings.5.scd | gzip -c > /target/man/alacritty-bindings.5.gz
scdoc < extra/man/alacritty-escapes.7.scd  | gzip -c > /target/man/alacritty-escapes.7.gz

CONTAINER_SCRIPT

log "Build completed successfully!"

# -----------------------------------------------------------------------------
# Install the terminfo
# -----------------------------------------------------------------------------
step "Install Alacritty"
log "Installing the terminfo..."
sudo tic -xe alacritty,alacritty-direct "$ALACRITTY_SRC/extra/alacritty.info"

# -----------------------------------------------------------------------------
# Install the desktop entry and icon
# -----------------------------------------------------------------------------
log "Installing the desktop entry and icon..."
# /usr/share/pixmaps is the path the shipped .desktop file expects; the entry
# itself goes to /usr/local/share/applications, where locally built software
# belongs (it is on the default XDG_DATA_DIRS).
sudo install -D -m 644 "$ALACRITTY_SRC/extra/logo/alacritty-term.svg" /usr/share/pixmaps/Alacritty.svg
sudo desktop-file-install --dir=/usr/local/share/applications "$ALACRITTY_SRC/extra/linux/Alacritty.desktop"
sudo update-desktop-database /usr/local/share/applications

# -----------------------------------------------------------------------------
# Install the man pages
# -----------------------------------------------------------------------------
log "Installing the man pages..."
sudo install -D -m 644 "$ALACRITTY_TARGET/man/alacritty.1.gz" /usr/local/share/man/man1/alacritty.1.gz
sudo install -D -m 644 "$ALACRITTY_TARGET/man/alacritty-msg.1.gz" /usr/local/share/man/man1/alacritty-msg.1.gz
sudo install -D -m 644 "$ALACRITTY_TARGET/man/alacritty.5.gz" /usr/local/share/man/man5/alacritty.5.gz
sudo install -D -m 644 "$ALACRITTY_TARGET/man/alacritty-bindings.5.gz" /usr/local/share/man/man5/alacritty-bindings.5.gz
sudo install -D -m 644 "$ALACRITTY_TARGET/man/alacritty-escapes.7.gz" /usr/local/share/man/man7/alacritty-escapes.7.gz

# -----------------------------------------------------------------------------
# Install the completions
# -----------------------------------------------------------------------------
log "Installing the Zsh completions..."
install -D -m 644 "$ALACRITTY_SRC/extra/completions/_alacritty" "$ZSH_COMPLETIONS/_alacritty"

# -----------------------------------------------------------------------------
# Install the binary
# -----------------------------------------------------------------------------
# Last, because the check further up goes by its version: a run that is
# interrupted before this leaves the old one in place, and the next run does
# the whole installation again.
log "Installing Alacritty into /usr/local..."
sudo install -m 755 "$ALACRITTY_TARGET/release/alacritty" /usr/local/bin/alacritty

# -----------------------------------------------------------------------------
# Verify the installation
# -----------------------------------------------------------------------------
log "Alacritty installation completed successfully!"
/usr/local/bin/alacritty --version
log "Terminals that are already open keep the old binary until restarted."

setup_end
