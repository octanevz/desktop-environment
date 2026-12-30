#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Asks once whether to pull the Docker images listed below, so that the
#   first "docker run" of one does not start with a large download
# - Removes the previous version of each image a pull replaced
# - Stops at the first image that cannot be pulled. Only when update-all.sh
#   runs it, with KEEP_GOING=1, it pulls the others and lists what failed
#
# The answer covers all of them and defaults to no: they are large, and
# "docker run" fetches a missing one anyway. A no completes the script like a
# yes does; run it again with --force to change your mind, or to update the
# images already here.
#
# Set PULL_DOCKER_IMAGES=1 to pull them without being asked, or
# PULL_DOCKER_IMAGES=0 not to. With no terminal to ask on and the variable
# unset, nothing is pulled.
#
# Run this AFTER setup-01-devtools.sh, which installs Docker and adds you to
# the docker group - the group only takes effect at the login after it.
# =============================================================================

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
# Each entry is an image and its approximate download size, listed above the
# question; unpacked, an image takes several times that on disk. The sizes
# date from December 2026 and are only there for orientation.
#
# All of these are floating tags, so pulling again months later fetches a
# different image. Note that the -trixie suffix is the image's own base
# distribution, not the host's.
#
# ubuntu:26.04 is the image setup-03-alacritty.sh compiles in. After a no,
# that script's "docker run" pulls it if it is missing.
DOCKER_IMAGES=(
    "ubuntu:26.04|40 MB"
    "postgres:18-trixie|170 MB"
    "quay.io/jupyter/scipy-notebook:latest|1.4 GB"
    "quay.io/jupyter/pytorch-notebook:latest|1.6 GB"
)

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
setup_begin "$@"
log_run "$@"
if [ "${KEEP_GOING:-0}" = "1" ]; then
    collect_failures
else
    stop_at_failure
fi
use_local_docker

# -----------------------------------------------------------------------------
# Ask whether to pull the images
# -----------------------------------------------------------------------------
# Asked before anything else, so that the downloads run unattended after the
# answer. update-all.sh asks on its own and runs this script with the answer.
step "Pull the Docker images"
echo "Images and approximate download sizes:"
for entry in "${DOCKER_IMAGES[@]}"; do
    printf '  %-42s %s\n' "${entry%%|*}" "${entry##*|}"
done
ask_once PULL_DOCKER_IMAGES "Pull or update all of them?"

if [ "$PULL_DOCKER_IMAGES" = "0" ]; then
    log "Not pulling any images."
    log "Run this script again with --force to pull them later."
    setup_end
    exit 0
fi

# -----------------------------------------------------------------------------
# Check the prerequisites
# -----------------------------------------------------------------------------
# The same check setup-03-alacritty.sh makes, and for the same reason: a
# daemon that cannot be reached - the docker group not in effect yet, most
# likely - is reported with the fix, rather than as the raw error of the
# first pull. Above setup_invalidate, since it leaves the machine untouched.
log "Checking the prerequisites..."
if ! command -v docker > /dev/null 2>&1; then
    echo "Docker is not installed. Run setup-01-devtools.sh first." >&2
    exit 1
fi

if ! docker info > /dev/null 2>&1; then
    echo "Cannot talk to the Docker daemon. Make sure it is running and that" >&2
    echo "you have logged out and back in since setup-01-devtools.sh added you" >&2
    echo "to the docker group." >&2
    exit 1
fi

# Nothing between here and the end leaves the machine untouched - it pulls
# images straight away - so the completion marker goes now.
setup_invalidate

# -----------------------------------------------------------------------------
# Pull the images
# -----------------------------------------------------------------------------
# Pulling a moved tag does not remove what it replaces: the tag is repointed at
# the new image and the old one is left behind untagged, keeping whichever
# layers the new image does not share. Only the previous version of each image
# pulled here is removed, by remembering its ID across the pull - a blanket
# "docker image prune" would also delete unrelated untagged images that have
# nothing to do with this script.
pull_image() {
    local image="$1" old_id new_id old_tags
    old_id="$(docker image inspect --format '{{.Id}}' "$image" 2> /dev/null || true)"

    docker pull "$image"

    new_id="$(docker image inspect --format '{{.Id}}' "$image")"

    if [ -z "$old_id" ] || [ "$old_id" = "$new_id" ]; then
        return
    fi

    # Docker may have dropped the old image already, in which case there is
    # nothing left to clean up.
    if ! docker image inspect "$old_id" > /dev/null 2>&1; then
        return
    fi

    # The pull replaced the image. Remove the previous one, but only if the
    # pull left it untagged - if it still carries a tag, something else refers
    # to it and it is not ours to delete. Docker deletes an image by ID as long
    # as it has at most one tag, so this check is what protects that tag. The
    # inspect is its own statement so that a failure ends the function (set -e)
    # instead of reading as "no tags left".
    old_tags="$(docker image inspect --format '{{len .RepoTags}}' "$old_id")"
    if [ "$old_tags" != "0" ]; then
        log "Previous $image is still tagged elsewhere - keeping it."
        return
    fi

    log "Removing the previous $image (${old_id:7:12})..."
    if ! docker image rm "$old_id" > /dev/null 2>&1; then
        log "Could not remove it - a container is probably still using it."
    fi
}

log "Pulling the images..."
for entry in "${DOCKER_IMAGES[@]}"; do
    attempt "the image ${entry%%|*}" pull_image "${entry%%|*}"
done

setup_end
