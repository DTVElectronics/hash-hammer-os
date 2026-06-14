#!/usr/bin/env bash
set -o pipefail
ROOTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export LANG=en_US.UTF-8
cd "${ROOTDIR}"
source ./setup hash-hammer "${ROOTDIR}/build/hash-hammer" || exit 1
exec bitbake -k hash-hammer-daemons
