{
  config,
  lib,
  modulesPath,
  pkgs,
  hostPkgs,
  ...
}:

{
  imports = [
    (modulesPath + "/virtualisation/vz-vm.nix")
  ];

  # The VZ module hardcodes a tmpfs root and mounts the data disk at
  # /nix. Use the data disk as the root instead so system state, home,
  # and the writable Nix store all persist. mkVMOverride has priority
  # 10, so override it with priority 9.
  fileSystems = {
    "/" = lib.mkOverride 9 {
      device = "/dev/vdb";
      fsType = "ext4";
      autoFormat = true;
      neededForBoot = true;
    };
    "/nix" = lib.mkOverride 9 { enable = false; };
  };

  nixpkgs.hostPlatform = "aarch64-linux";

  virtualisation = {
    host.pkgs = hostPkgs;
    vz = {
      console = "log";
      # Relative to VZVM_STATE_DIR, so installed packages persist.
      diskImage = "disk.img";
      forwardPorts = [
        {
          guest.port = 22;
          host.port = config.vm.ssh.hostPort;
        }
      ];
    };
  };

  vm = {
    # The default macOS user UID.
    uid = lib.mkDefault 501;
    home = lib.mkDefault "/Users/${config.vm.user}";
    preStart = ''
      export VZVM_STATE_DIR="$stateDir"
    '';
  };
}
