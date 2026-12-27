#!/usr/bin/env bash
set -euo pipefail

# Build with Nix using deterministic options
nix build --option sandbox true

# Copy output to mapped volume
cp -fv /opt/nixbuild/result/firmware.fd /opt/build/OVMF.amdsev.fd
