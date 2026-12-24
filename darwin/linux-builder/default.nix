{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.nix.linux-builder;

  home = "/var/empty";

  # Run only the VZ monitor as the dedicated user. The state directory must stay
  # root-owned because the root raw runner still writes into it. A relative
  # diskImage resolves against the daemon's working directory because
  # VZVM_STATE_DIR is unset. The wrapper assumes console = "log".
  mkVzvm =
    diskImage:
    pkgs.writeTextFile {
      name = "vzvm-as-user";
      executable = true;
      destination = "/bin/vzvm";
      text = ''
        #!/bin/sh
        set -eu
        umask 077

        export HOME=${home}
        export USER=${cfg.user}
        export LOGNAME=${cfg.user}
        export TMPDIR=/tmp

        ${lib.optionalString (diskImage != null) ''
          ${pkgs.coreutils}/bin/chown ${cfg.user} "${diskImage}"
          ${pkgs.coreutils}/bin/chmod 0600 "${diskImage}"
        ''}

        exec ${pkgs.runit}/bin/chpst -u ${cfg.user} ${pkgs.vzvm}/bin/vzvm "$1"
      '';
    };
in

{
  options.nix.linux-builder = {
    enhance = lib.mkEnableOption "running the Linux builder's vzvm process as a dedicated user";

    user = lib.mkOption {
      type = lib.types.str;
      default = "linux-builder";
      description = ''
        Host user that runs the Linux builder's `vzvm` process when
        {option}`nix.linux-builder.enhance` is enabled. Its group uses the
        same name.
      '';
    };

    uid = lib.mkOption {
      type = lib.types.int;
      default = 591;
      description = ''
        UID of the Linux builder host user. The same number is used as the GID
        of its group. It must not collide with an existing macOS user or group.
      '';
    };
  };

  config = lib.mkIf cfg.enhance {
    nix.linux-builder = {
      enable = true;
      package = lib.mkDefault pkgs.darwin.linux-builder-vz;
      config = { config, ... }: {
        virtualisation.cores = lib.mkDefault 2;
        # Memory-heavy builds need headroom above the default 3 GiB.
        virtualisation.darwin-builder.memorySize = lib.mkDefault (4 * 1024);
        virtualisation.vz.package = mkVzvm config.virtualisation.vz.diskImage;
      };
    };

    system.activationScripts.preActivation.text = lib.mkAfter ''
      chown root:${toString cfg.uid} "${cfg.workingDirectory}"
    '';

    users.knownGroups = [ cfg.user ];
    users.knownUsers = [ cfg.user ];
    users.groups.${cfg.user} = {
      gid = cfg.uid;
      description = "Linux builder service group";
    };
    users.users.${cfg.user} = {
      uid = cfg.uid;
      gid = config.users.groups.${cfg.user}.gid;
      inherit home;
      shell = "/usr/bin/false";
      description = "Linux builder service user";
    };
  };
}
