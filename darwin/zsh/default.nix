{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ../../lib/my.nix) mkReplaceStringsModule;
  inputs = import ../../inputs { };
  modulesPath = inputs.nixpkgs.outPath + "/nixos/modules";
in

{
  # https://github.com/NixOS/nixpkgs/blob/master/nixos/doc/manual/development/replace-modules.section.md
  # zsh module from nix-darwin is outdated, use the one from nixos
  disabledModules = [ "programs/zsh" ];

  # `hostname` on macOS does not accept `--fqdn` arg
  imports = [
    (mkReplaceStringsModule
      [ "HOST=$(\${lib.getExe pkgs.unixtools.hostname} --fqdn)" "./zinputrc" ]
      [
        "HOST=$(hostname -f)"
        (modulesPath + "/programs/zsh/zinputrc")
      ]
      (modulesPath + "/programs/zsh/zsh.nix")
    )
  ];

  config = lib.mkIf config.programs.zsh.enable {
    # Important, the zsh module from nixos uses `__NIXOS_SET_ENVIRONMENT_DONE`,
    # but nix-darwin sets `__NIX_DARWIN_SET_ENVIRONMENT_DONE`, without this,
    # tools like `nix shell` are broken
    environment.variables.__NIXOS_SET_ENVIRONMENT_DONE = "1";

    # `/usr/bin/top` is setuid on macOS, ncurses ignores `TERMINFO` and
    # `TERMINFO_DIRS` there, and its built-in directories lack `xterm-kitty`
    environment.shellAliases.top = "TERM=xterm-256color /usr/bin/top";

    # nix-darwin's zsh module is disabled above, so its known hashes for
    # /etc/zsh files are not applied. These are the macOS hashes from
    # nix-darwin/modules/programs/zsh/default.nix. Keep them in sync when
    # updating nix-darwin.
    environment.etc."zprofile".knownSha256Hashes = [
      "0235d3c1b6cf21e7043fbc98e239ee4bc648048aafaf6be1a94a576300584ef2" # macOS
      "f320016e2cf13573731fbee34f9fe97ba867dd2a31f24893d3120154e9306e92" # macOS 26b1 and higher
    ];

    environment.etc."zshrc".knownSha256Hashes = [
      "fb5827cb4712b7e7932d438067ec4852c8955a9ff0f55e282473684623ebdfa1" # macOS
      "4d1ab5704f9d167a042fecac0d056c8a79a8ebd71e032d3489536c8db9ffe3e0" # macOS 26b1 and higher
    ];
  };
}
