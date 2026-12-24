{ pkgs, ... }:

let
  inherit (pkgs) lib;

  inputs = import ../inputs { };
  nixpkgs = inputs.nixpkgs.outPath;

  backends = {
    aarch64-darwin = ./backends/vz.nix;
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
              vm.user = config.my.user;
              vm.authorizedKeys = config.my.keys;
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
      runner = nixos.config.system.build.vm;
    in
    pkgs.writeShellApplication {
      name = "vm-${name}";
      text = ''
        stateDir="''${XDG_CACHE_HOME:-$HOME/.cache}/vm/vm-${name}"
        runDir="$stateDir/run"

        mkdir -p "$stateDir" "$runDir"
        chmod 700 "$stateDir"

        printf 'VM_PWD=%s\n' "$PWD" > "$runDir/env"

        export VM_RUN_DIR="$runDir"
        ${nixos.config.vm.preStart}
        exec ${lib.getExe runner}
      '';
      meta = {
        mainProgram = "vm-${name}";
        platforms = [ hostSystem ];
      };
    };
in
if backend == null then
  { }
else
  lib.mapAttrs' (name: program: lib.nameValuePair "vm-${name}" (mkApp name program)) programs
