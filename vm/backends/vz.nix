{
  config,
  lib,
  modulesPath,
  pkgs,
  hostPkgs,
  ...
}:

let
  # The VZ module builds its share list at Nix evaluation time. Wrap vzvm so
  # the vm-* launchers can append shares chosen at run time.
  vzvm = hostPkgs.writeShellApplication {
    name = "vzvm";
    text = ''
      config="$1"

      if [ -n "''${VM_SHARES:-}" ]; then
        merged="''${config%.json}-shares.json"
        ${lib.getExe hostPkgs.jq} --arg shares "$VM_SHARES" '
          .shares = ((.shares // []) +
            ($shares | split(":") | to_entries | map({tag: "vm-shares-\(.key)", path: .value})))
        ' "$config" > "$merged"
        config="$merged"
      fi

      exec ${lib.getExe hostPkgs.vzvm} "$config"
    '';
  };
in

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
      package = vzvm;
      forwardPorts = [
        {
          guest.port = 22;
          host.port = config.vm.ssh.hostPort;
        }
      ]
      ++ config.vm.forwardPorts;
    };
  };

  # Forwarded ports arrive over vsock, so bridge each guest vsock listener
  # to the loopback TCP service the guest program listens on.
  systemd.sockets = lib.listToAttrs (
    map (
      port:
      lib.nameValuePair "vm-port-${toString port.guest.port}" {
        listenStreams = [ "vsock::${toString port.guest.port}" ];
        wantedBy = [ "sockets.target" ];
      }
    ) config.vm.forwardPorts
  );

  systemd.services = lib.listToAttrs (
    map (
      port:
      let
        name = "vm-port-${toString port.guest.port}";
      in
      lib.nameValuePair name {
        requires = [ "${name}.socket" ];
        after = [ "${name}.socket" ];
        serviceConfig.ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd 127.0.0.1:${toString port.guest.port}";
      }
    ) config.vm.forwardPorts
  );

  vm = {
    # The default macOS user UID.
    uid = lib.mkDefault 501;
    home = lib.mkDefault "/Users/${config.vm.user}";
    preStart = ''
      export VZVM_STATE_DIR="$stateDir"
    '';
  };
}
