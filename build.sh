#!/usr/bin/env bash
# Source the setup for the hash-hammer machine and build the image.
set -o pipefail
ROOTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export LANG=en_US.UTF-8
cd "${ROOTDIR}"
mkdir -p "${ROOTDIR}/build/hash-hammer"
# shellcheck disable=SC1091
source ./setup hash-hammer "${ROOTDIR}/build/hash-hammer" || exit 1
exec bitbake core-image-full-cmdline
