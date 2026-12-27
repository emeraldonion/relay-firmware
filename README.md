# relay-firmware

> [!WARNING]  
> Still under development. This firmware build is not yet booting our production relays.

This repo houses the OVMF firmware used by [Emerald Onion](https://emeraldonion.org/)'s Tor relay images.

It builds OVMF reproducibly, as this artefact is needed as part of the process to generate SEV-SNP hashes to use for attestation purposes.

Based on [aws/uefi](https://github.com/aws/uefi) but without all of Amazon's patches, and aiming to track OVMF upstream updates more rapidly.
