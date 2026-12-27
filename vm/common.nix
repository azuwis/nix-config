{
  config,
  lib,
  pkgs,
  ...
}:

let
  home = config.vm.home;
  runtimeDir = "/run/vm";
  user = config.vm.user;
in

{
  options.vm = {
    authorizedKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "SSH public keys authorized for the guest user.";
    };

    forwardPorts = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            host.address = lib.mkOption {
              type = lib.types.str;
              default = "127.0.0.1";
              description = "Host address to listen on.";
            };
            host.port = lib.mkOption {
              type = lib.types.port;
              description = "Host port to listen on.";
            };
            guest.port = lib.mkOption {
              type = lib.types.port;
              description = "Guest TCP port to forward to.";
            };
          };
        }
      );
      default = [ ];
      description = "Additional host TCP ports forwarded to guest TCP services.";
    };

    gid = lib.mkOption {
      type = lib.types.int;
      default = 100;
      description = ''
        Guest primary GID. Must match the host user's primary GID when the
        shared filesystem uses guest credentials.
      '';
    };

    home = lib.mkOption {
      type = lib.types.str;
      default = "/home/${config.vm.user}";
      description = ''
        Guest home directory. Defaults to /home/<user> unless the backend
        overrides it.
      '';
    };

    preStart = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Shell commands executed on the host before starting the VM.
        Set by backends.
      '';
    };

    runner = lib.mkOption {
      type = lib.types.package;
      default = config.system.build.vm;
      description = ''
        Host package that launches the VM. Backends can wrap the generated
        system.build.vm runner, for example to add runtime shared directories.
      '';
    };

    ssh.hostPort = lib.mkOption {
      type = lib.types.port;
      description = "Host port forwarded to the guest SSH server.";
    };

    uid = lib.mkOption {
      type = lib.types.int;
      default = 1000;
      description = ''
        Guest UID. Must match the host user's numeric UID so the guest user can
        access host-owned shared files as their owner.
      '';
    };

    user = lib.mkOption {
      type = lib.types.str;
      description = "Guest username.";
    };
  };

  config = {
    environment.systemPackages = with pkgs; [
      bashInteractive
      cacert
      coreutils
      curl
      diffutils
      fd
      file
      findutils
      gawk
      gh
      git
      gnugrep
      gnused
      gnutar
      gzip
      jq
      jujutsu
      less
      nix
      openssh
      procps
      python3
      ripgrep
      socat
      tinyxxd
      unzip
      which
      xz
      zstd
    ];

    i18n.defaultLocale = "en_US.UTF-8";

    networking.hostName = "vm";

    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];

    services = {
      getty.enable = false;
      openssh = {
        enable = true;
        settings = {
          KbdInteractiveAuthentication = false;
          PasswordAuthentication = false;
          PermitRootLogin = "prohibit-password";
        };
      };
    };

    system.stateVersion = lib.trivial.release;

    # Shared directories are mounted at their original host paths. The
    # launcher writes a VM_SHARES environment file to the runtime share, and
    # this service mounts the listed paths. Missing or empty targets are
    # mountpoints, while targets with content are guest directories and are
    # left alone.
    systemd.services = {
      vm-shares = {
        after = [ "local-fs.target" ];
        path = [ pkgs.util-linux ];
        requires = [ "local-fs.target" ];
        script = ''
          set -eu

          if [ -z "''${VM_SHARES:-}" ]; then
            exit 0
          fi

          shopt -s nullglob dotglob
          IFS=: read -r -a targets <<< "$VM_SHARES"
          index=0
          for target in "''${targets[@]}"; do
            tag="vm-shares-$index"
            index=$((index + 1))

            if [ ! -e "$target" ]; then
              mkdir -p "$target"
            fi

            if [ -L "$target" ] || [ ! -d "$target" ]; then
              echo "vm-shares: $target is not a directory, not mounting" >&2
              continue
            fi

            entries=("$target"/*)
            if [ "''${#entries[@]}" -ne 0 ]; then
              printf 'vm-shares: %s is not empty, not mounting. Force mount with: mount -t virtiofs %q %q\n' "$target" "$tag" "$target" >&2
              continue
            fi

            mount -t virtiofs "$tag" "$target" || echo "vm-shares: failed to mount $tag at $target" >&2
          done
        '';
        serviceConfig = {
          EnvironmentFile = "${runtimeDir}/shares";
          RemainAfterExit = true;
          Type = "oneshot";
        };
        wantedBy = [ "multi-user.target" ];
      };
    };

    users.users.${user} = {
      createHome = true;
      group = "users";
      inherit home;
      isSystemUser = true;
      openssh.authorizedKeys.keys = config.vm.authorizedKeys;
      shell = pkgs.bashInteractive;
      uid = config.vm.uid;
    };

    users.users.root.openssh.authorizedKeys.keys = config.vm.authorizedKeys;

    virtualisation = {
      cores = lib.mkDefault 4;
      diskSize = lib.mkDefault (20 * 1024);
      memorySize = lib.mkDefault 4096;
      sharedDirectories.runtime = {
        source = ''"$VM_RUN_DIR"'';
        target = runtimeDir;
      };
      # Keep the writable store on disk so installed packages survive restarts.
      writableStoreUseTmpfs = lib.mkDefault false;
    };
  };
}
