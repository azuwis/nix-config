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
  workShareDir = "${home}/.vm-shares";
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

    workShare.enable = lib.mkEnableOption "the project work share" // {
      default = true;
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

    # NixOS requires static sharedDirectory targets. Bind the project share at
    # the original host path so paths recorded by tools match. Mark every
    # mountpoint directory so an existing guest directory is never hidden.
    systemd.services = lib.mkIf config.vm.workShare.enable {
      sshd = {
        after = [ "vm-shares.service" ];
        requires = [ "vm-shares.service" ];
      };

      "sshd-vsock@" = {
        after = [ "vm-shares.service" ];
        requires = [ "vm-shares.service" ];
      };

      vm-shares = {
        after = [ "local-fs.target" ];
        path = [ pkgs.util-linux ];
        requires = [ "local-fs.target" ];
        script = ''
          set -eu

          marker=.vm-shares-mount

          if [ ! -e "$VM_PWD" ]; then
            mkdir -p "$VM_PWD"
            touch "$VM_PWD/$marker"
          fi

          if [ -e "$VM_PWD/$marker" ]; then
            mount --bind "${workShareDir}" "$VM_PWD"
          fi
        '';
        serviceConfig = {
          EnvironmentFile = "${runtimeDir}/env";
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
      sharedDirectories = lib.mkMerge [
        {
          runtime = {
            source = ''"$VM_RUN_DIR"'';
            target = runtimeDir;
          };
        }
        (lib.mkIf config.vm.workShare.enable {
          work = {
            source = ''"$PWD"'';
            target = workShareDir;
          };
        })
      ];
      # Keep the writable store on disk so installed packages survive restarts.
      writableStoreUseTmpfs = lib.mkDefault false;
    };
  };
}
