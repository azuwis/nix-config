{
  config,
  lib,
  hostPkgs,
  modulesPath,
  ...
}:

let
  realRunner = config.system.build.vm;

  inherit
    (import (modulesPath + "/../lib/store-registration-info.nix") {
      inherit hostPkgs;
      rootPaths = config.virtualisation.additionalPaths;
    })
    regInfo
    regInfoPath
    ;

  # Host-built erofs store image, named by closure hash so only a changed guest rebuilds it.
  # A derivation is not an option: it would put the image in the Nix store.
  storeClosureInfo = hostPkgs.closureInfo {
    rootPaths = [
      config.system.build.toplevel
      regInfo
    ];
  };

  storeImageName = "store-${lib.head (lib.splitString "-" (baseNameOf (toString storeClosureInfo)))}.img";

  # qemu-vm computes its shared directory list at evaluation time. VM_SHARES
  # is only known at launch time, so run an outer run-qemu to manage one
  # virtiofsd per runtime share and pass the matching devices to the real
  # runner. The generated runner forwards extra arguments to QEMU.
  runQemu = hostPkgs.callPackage (modulesPath + "/virtualisation/run-qemu") {
    qemu = config.virtualisation.qemu.package;
  };

  runner = hostPkgs.writeShellApplication {
    name = "run-qemu-vm";
    runtimeInputs = [ hostPkgs.coreutils ];
    text = ''
      imageDir="''${VM_RUN_DIR%/*}"
      mkdir -p "$imageDir"
      storeImage="$imageDir/${storeImageName}"

      if [ ! -f "$storeImage" ]; then
        echo "Building Nix store image, this can take a minute on first boot..." >&2

        # Build into a temp file so an interrupted run leaves no truncated image behind.
        storeImageTmp="$storeImage.tmp.$$"
        # shellcheck disable=SC2064
        trap "rm -f '$storeImageTmp'" EXIT

        ${import (modulesPath + "/../lib/erofs-store-image.nix") {
          inherit hostPkgs;
          storePaths = "${storeClosureInfo}/store-paths";
          label = "nix-store";
          destination = ''"$storeImageTmp"'';
        }}
        mv "$storeImageTmp" "$storeImage"
        trap - EXIT

        # Images from previous generations are dead weight and cheap to rebuild.
        find "$imageDir" -maxdepth 1 -name 'store-*.img' ! -name ${lib.escapeShellArg storeImageName} -delete
      fi

      export VM_STORE_IMAGE="$storeImage"
      export NIX_DISK_IMAGE="$imageDir/disk.qcow2"
      # qemu-vm's regInfoParam is disabled with the built-in store options, and
      # boot.kernelParams would recurse because additionalPaths includes the toplevel.
      export QEMU_KERNEL_PARAMS="''${QEMU_KERNEL_PARAMS:+$QEMU_KERNEL_PARAMS }regInfo=${regInfoPath}"

      if [ -z "''${VM_SHARES:-}" ]; then
        exec ${lib.getExe realRunner} "$@"
      fi

      sockDir="$imageDir/virtiofsd"
      mkdir -p "$sockDir"

      shareDefs=()
      qemuArgs=()
      IFS=: read -r -a paths <<< "$VM_SHARES"
      index=0
      for path in "''${paths[@]}"; do
        tag="vm-shares-$index"
        rm -f "$sockDir/$tag"
        shareDefs+=("$tag:$path:auto:readwrite")
        qemuArgs+=(
          "-chardev" "socket,id=$tag,path=$sockDir/$tag"
          "-device" "vhost-user-fs-pci,chardev=$tag,tag=$tag"
        )
        index=$((index + 1))
      done

      exec ${lib.getExe runQemu} \
        --virtiofs-dir "$sockDir" \
        --virtiofs-paths "''${shareDefs[@]}" \
        -- ${lib.getExe realRunner} "''${qemuArgs[@]}" "$@"
    '';
  };
in

{
  imports = [
    (modulesPath + "/virtualisation/qemu-vm.nix")
    (
      { lib, ... }:
      {
        # qemu-vm adds test-driver shares (xchg/shared) that the VM apps do not use.
        # Filter them after common.nix and the VM programs have added their shares.
        options.virtualisation.sharedDirectories = lib.mkOption {
          apply =
            defs:
            removeAttrs defs [
              "xchg"
              "shared"
            ];
        };
      }
    )
  ];

  nixpkgs.hostPlatform = hostPkgs.stdenv.hostPlatform.system;

  # virtiofsd runs as the host user, so the guest uid and gid must match the
  # host user's primary uid and gid.
  users = {
    groups.${config.vm.user}.gid = config.vm.gid;
    users.${config.vm.user}.group = lib.mkForce config.vm.user;
  };

  virtualisation = {
    host.pkgs = hostPkgs;
    graphics = false;
    # qemu-vm's own store image is rebuilt into $TMPDIR on every start and has
    # no prebuilt image hook. Disable it and the host store share, then attach the
    # cached EROFS image built by the runner through the public drive and
    # filesystem options.
    useNixStoreImage = false;
    mountHostNixStore = false;
    writableStore = lib.mkDefault true;
    qemu.drives = [
      {
        name = "nix-store";
        file = ''"$VM_STORE_IMAGE"'';
        driveExtraOpts = {
          format = "raw";
          readonly = "on";
        };
        deviceExtraOpts.bootindex = "2";
      }
    ];
    fileSystems = {
      "/nix/.ro-store" = {
        device = "/dev/disk/by-label/nix-store";
        fsType = "erofs";
        neededForBoot = true;
        options = [ "ro" ];
      };
      "/nix/store" =
        if config.virtualisation.writableStore then
          {
            overlay = {
              lowerdir = [ "/nix/.ro-store" ];
              upperdir = "/nix/.rw-store/upper";
              workdir = "/nix/.rw-store/work";
            };
          }
        else
          {
            device = "/nix/.ro-store";
            fsType = "none";
            options = [ "bind" ];
          };
    };
    forwardPorts = [
      {
        host.address = "127.0.0.1";
        host.port = config.vm.ssh.hostPort;
        guest.port = 22;
      }
    ]
    ++ map (forward: {
      inherit (forward) guest host;
    }) config.vm.forwardPorts;
  };

  vm = {
    runner = runner;
  };
}
