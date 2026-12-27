#!/usr/bin/env bash
set -euo pipefail

# Label group for CI
echo "::group::Building EDK2 firmware"
trap 'echo "::endgroup::"' EXIT

# Build base container Nix
podman build \
    --arch=amd64 \
    -t firmwarebuilder \
    .

# Run build inside base container, including
# the --privileged flag so the Nix sandbox
# works properly
podman run \
    --arch=amd64 \
    --rm -it \
    --privileged \
    -v "$(pwd)/build:/opt/build:Z" \
    localhost/firmwarebuilder

# Output SHA256 hash of built firmware
sha256sum build/OVMF.amdsev.fd
