{ pkgs, ... }:

let
  inherit (pkgs) lib;

  inputs = import ../inputs { };
  nixpkgs = inputs.nixpkgs.outPath;

  backends = {
    aarch64-darwin = ./backends/vzvm.nix;
    aarch64-linux = ./backends/qemu.nix;
    x86_64-linux = ./backends/qemu.nix;
  };
  programs = lib.packagesFromDirectoryRecursive {
    callPackage = file: _: file;
    directory = ./programs;
  };

  hostSystem = pkgs.stdenv.hostPlatform.system;
  backend = backends.${hostSystem} or null;

  mkNixos =
    backend: program:
    import (nixpkgs + "/nixos") {
      system = null;
      specialArgs = {
        inherit inputs;
        hostPkgs = pkgs;
      };
      configuration = {
        imports = [
          (nixpkgs + "/nixos/modules/profiles/minimal.nix")
          ./common.nix
          ../common/my
          ../common/nixpkgs
          (
            { config, ... }:
            {
              vm = {
                user = config.my.user;
                authorizedKeys = config.my.keys;
              }
              // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
                # Match the host user so shared files have the expected owner.
                uid = lib.mkDefault config.my.uid;
                gid = lib.mkDefault config.my.gid;
              }
              // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
                # The default macOS user UID.
                uid = lib.mkDefault 501;
              };
            }
          )
          backend
          program
        ];
      };
    };

  mkApp =
    name: program:
    let
      nixos = mkNixos backend program;
      runner = nixos.config.vm.runner;
      appName = "vm-${name}";
    in
    pkgs.writeShellApplication {
      name = appName;
      runtimeInputs = [ pkgs.coreutils ];
      text = ''
        if [ "''${1:-}" = "-h" ] || [ "''${1:-}" = "--help" ]; then
          printf 'Usage: %s [DIRECTORY...]\n' "${appName}"
          exit 0
        fi

        stateDir="''${XDG_CACHE_HOME:-$HOME/.cache}/vm/${appName}"
        runDir="$stateDir/run"
        shareFile="$runDir/shares"

        mkdir -p "$stateDir" "$runDir"
        chmod 700 "$stateDir"

        shares=""
        for path in "$@"; do
          # Preserve logical host paths such as /etc/nixos on macOS.
          # `realpath -s` cleans dot segments without resolving symlinks, but
          # resolves the physical cwd for relative operands, so anchor those
          # at $PWD first. `-m` lets a missing path reach the directory check
          # below, which validates the normalized path that gets shared.
          if [ -n "$path" ]; then
            case "$path" in
              /*) ;;
              *) path="$PWD/$path" ;;
            esac
            path=$(realpath -s -m -- "$path")
          fi

          if [ ! -d "$path" ]; then
            printf '%s: not a directory: %s\n' "${appName}" "$path" >&2
            exit 1
          fi

          case "$path" in
            *[[:cntrl:]]* | *\\* | *:* | *[[:space:]])
              printf '%s: unsupported character in path: %s\n' "${appName}" "$path" >&2
              exit 1
              ;;
          esac
          shares="''${shares:+$shares:}$path"
        done

        export VM_SHARES="$shares"
        printf 'VM_SHARES=%s\n' "$VM_SHARES" > "$shareFile"

        export VM_RUN_DIR="$runDir"
        ${nixos.config.vm.preStart}
        exec ${lib.getExe runner}
      '';
      meta = {
        mainProgram = appName;
        platforms = [ hostSystem ];
      };
    };
in
if backend == null then
  { }
else
  lib.mapAttrs' (name: program: lib.nameValuePair "vm-${name}" (mkApp name program)) programs
