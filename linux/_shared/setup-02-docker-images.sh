#!/bin/bash
set -euo pipefail

# =============================================================================
# This script performs the following tasks:
# - Asks once whether to pull the Docker images listed below, so that the
#   first "docker run" of one does not start with a large download
# - Removes the previous version of each image a pull replaced, unless a
#   container still uses it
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

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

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
# BUILD_IMAGE, from distro.sh of the release, is the image that
# setup-03-alacritty.sh compiles in: ubuntu:26.04 or debian:13. After a no, the
# "docker run" of that script pulls it if it is missing.
DOCKER_IMAGES=(
    "$BUILD_IMAGE|50 MB"
    "postgres:18-trixie|170 MB"
    "quay.io/jupyter/scipy-notebook:latest|1.4 GB"
    "quay.io/jupyter/pytorch-notebook:latest|1.6 GB"
)

setup_begin "$@"
log_run "$@"
# Not for a KEEP_GOING that is set in the terminal for something else.
if [ "${KEEP_GOING:-0}" = "1" ] && [ "$CALLER" = "update-all" ]; then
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
say_docker_space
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
need_from setup-01-devtools docker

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
#
# Only the message of Docker tells an image that is not there from a question
# it could not answer. A failure names the Docker of this machine in its
# command, because the terminal may have another one selected; with DOCKER_HOST
# set, --context would not help.
LOCAL_DOCKER="docker -H unix:///var/run/docker.sock"

# image_info FORMAT IMAGE - prints it, or nothing when there is no such image.
# Fails when Docker could not say.
image_info() {
    local output
    if output="$(docker image inspect --format "$1" "$2" 2> "$TMP_DIR/docker-error")"; then
        printf '%s\n' "$output"
        return
    fi
    if grep -qi 'no such image' "$TMP_DIR/docker-error"; then
        return
    fi
    cat "$TMP_DIR/docker-error" >&2
    return 1
}

pull_image() {
    local image="$1" old_id new_id old_tags message
    # A failure before or in the pull ends the part, and running this script
    # again repeats it.
    old_id="$(image_info '{{.Id}}' "$image")"

    docker pull "$image"

    # From here on, the next run would no longer know the old image.
    if ! new_id="$(image_info '{{.Id}}' "$image")" || [ -z "$new_id" ]; then
        if [ -z "$old_id" ]; then
            return 1
        fi
        not_checked "$image" "$old_id"
        return
    fi
    if [ -z "$old_id" ] || [ "$old_id" = "$new_id" ]; then
        return
    fi

    # The pull replaced the image. Remove the previous one, but only if the
    # pull left it untagged - if it still carries a tag, something else refers
    # to it and it is not ours to delete. Docker deletes an image by ID as long
    # as it has at most one tag, so this check is what protects that tag.
    # Docker may also have dropped the old image already.
    if ! old_tags="$(image_info '{{len .RepoTags}}' "$old_id")"; then
        not_checked "$image" "$old_id"
        return
    fi
    if [ -z "$old_tags" ]; then
        return
    elif [ "$old_tags" != "0" ]; then
        log "Previous $image is still tagged elsewhere - keeping it."
        return
    fi

    log "Removing the previous $image (${old_id:7:12})..."
    if message="$(docker image rm "$old_id" 2>&1)" || [[ "${message,,}" == *"no such image"* ]]; then
        return
    elif [[ "$message" == *"conflict:"* ]]; then
        left_out "the previous $image (${old_id:7:12}), which a container or another image uses"
    else
        echo "$message" >&2
        failed "the removal of the previous $image; only if it still has no tag - $LOCAL_DOCKER image rm $old_id"
    fi
}

# not_checked IMAGE OLD_ID - for a pull that succeeded, when Docker could not
# say afterwards whether the old image can go.
not_checked() {
    failed "the check of the previous $1, which can be removed if this prints [] - $LOCAL_DOCKER image inspect --format '{{.RepoTags}}' $2"
}

log "Pulling the images..."
for entry in "${DOCKER_IMAGES[@]}"; do
    attempt "the image ${entry%%|*}" pull_image "${entry%%|*}"
done

setup_end
