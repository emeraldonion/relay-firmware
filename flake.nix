{
  description = "OVMF SEV Firmware";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/26.05";
  };

  outputs = { self, nixpkgs }:
    let
      lib = nixpkgs.lib;

      supportedSystems = [
        "x86_64-linux"
      ];

      forAllSystems = lib.genAttrs supportedSystems;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          ovmfsev-firmware =
            pkgs.stdenv.mkDerivation rec {
              pname = "ovmfsev-firmware";
              version = "edk2-stable202611";

              # Moved here out of build.sh where AWS had it, and converted to
              # use the epoch directly, rather than calling the `date` command
              SOURCE_DATE_EPOCH = "1541062800"; # 2018-11-01 09:00:00 UTC

              nativeBuildInputs = with pkgs; [
                acpica-tools
                git
                libuuid
                nasm
                ncurses
                python3
              ];

              buildInputs = with pkgs; [
                util-linux.dev
              ];

              # Do not allow the use of host binaries, for reproducibility's sake
              strictDeps = true;

              src = pkgs.fetchFromGitHub {
                owner = "tianocore";
                repo = "edk2";
                rev = "edk2-stable202611";
                fetchSubmodules = true;
                sha256 = "sha256-hPjDKOz02DYNYTAxA4qkTVQDK1wztn67e0fkj0tjE+g=";
              };

              patches = [
                ./patches/0001-add-build-script.patch
              ];

              # From Nix upstream:
              #   https://github.com/NixOS/nixpkgs/blob/nixos-25.11/pkgs/applications/virtualization/OVMF/default.nix#L140-L145
              # Resolves OpenSSL build error:
              #   https://github.com/tianocore/edk2/issues/11186#issuecomment-2967614183
              hardeningDisable = [
                "format"
                "stackprotector"
                "pic"
                "fortify"
              ];

              patchPhase = ''
                # We need a custom patch phase because the default one uses 
                # the `patch` utility, which doesn't support binary Git diffs.

                for patchFile in $patches; do
                echo "Patch $patchFile"
                GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@localhost git apply "$patchFile"
                done

                # Remove GRUB inclusion in SEV firmware (not currently using it and the scripts use
                # hardcoded binary paths which break Nix builds)
                sed -i '/^  PREBUILD *= *sh OvmfPkg\/AmdSev\/Grub\/grub\.sh/d' OvmfPkg/AmdSev/AmdSevX64.dsc
                sed -i '/OvmfPkg\/AmdSev\/Grub\/Grub\.inf/d' OvmfPkg/AmdSev/AmdSevX64.dsc
                sed -i '/OvmfPkg\/AmdSev\/Grub\/Grub\.inf/d' OvmfPkg/AmdSev/AmdSevX64.fdf
                sed -i '/grub\.efi/d; /ls.*AmdSev\/Grub/d' OvmfPkg/PlatformCI/AmdSevBuild.py

                # Normalise timestamps for reproducibility
                find . -type f -exec touch --date=@$SOURCE_DATE_EPOCH {} +
              '';

              buildPhase = ''
                # Ensure the Nix Python is exported as a var for scripts that read it
                export PYTHON_COMMAND="python3"

                # Patch shebangs so scripts can discover binaries in the Nix build env properly
                patchShebangs ./build.sh
                patchShebangs BaseTools/BinWrappers/PosixLike/

                ./build.sh
              '';

              installPhase = ''
                mkdir -p $out
                cp -fv firmware.fd $out/firmware.fd
              '';

              dontPatchELF = true;

              meta = {
                description = "OVMF SEV Firmware";
                homepage = "https://github.com/alexhaydock/ovmf-sev";
                platforms = lib.platforms.linux;
              };
            };

          default = self.packages.${system}.ovmfsev-firmware;
        }
      );
    };
}
