#!/usr/bin/env bash
# Source the setup for the hash-hammer machine and build the image.
set -o pipefail
ROOTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export LANG=en_US.UTF-8
cd "${ROOTDIR}"
mkdir -p "${ROOTDIR}/build/hash-hammer"
# shellcheck disable=SC1091
source ./setup hash-hammer "${ROOTDIR}/build/hash-hammer" || exit 1
# -k/--continue: keep building everything not dependent on a failed task, so a
# single recipe failure surfaces all remaining issues in one pass (useful while
# porting). Pass extra bitbake args via $@.
exec bitbake -k core-image-full-cmdline "$@"
