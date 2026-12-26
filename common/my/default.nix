{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption types;
in

{
  options.my = {
    user = mkOption { type = types.str; };
    name = mkOption { type = types.str; };
    email = mkOption { type = types.str; };
    uid = mkOption { type = types.int; };
    gid = mkOption {
      type = types.int;
      default = config.my.uid;
    };
    keys = mkOption { type = types.listOf types.singleLineStr; };
    domain = mkOption { type = types.str; };
    ca = mkOption { type = types.path; };
    builder = mkOption { type = types.str; };
  };

  config = {
    my = {
      inherit (import inputs.my.outPath)
        builder
        email
        domain
        keys
        ;
      user = "azuwis";
      uid = 1000;
      ca = ./ca.crt;
    };
  };
}
