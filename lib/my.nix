let
  filterAttrs =
    pred: set:
    removeAttrs set (builtins.filter (name: !pred name set.${name}) (builtins.attrNames set));
  getPaths =
    file: root:
    builtins.filter builtins.pathExists (
      map (dir: root + "/${dir}/${file}") (
        builtins.attrNames (filterAttrs (name: type: type == "directory") (builtins.readDir root))
      )
    );
in
{
  inherit getPaths;
  getModules = builtins.concatMap (getPaths "default.nix");
  getHmModules = builtins.concatMap (getPaths "home.nix");

  # Example:
  # imports = [
  #   (mkReplaceStringsModule [ ''"bzip2"'' ] [ "" ] (modulesPath + "/config/system-path.nix"))
  # ];
  mkReplaceStringsModule = from: to: module: {
    disabledModules = [ module ];
    imports = [
      (builtins.toFile (builtins.unsafeDiscardStringContext (baseNameOf module)) (
        # Discard the context of `to`, otherwise the generated file references
        # the store paths it mentions (e.g. nixpkgs) and lazy sources get copied
        # into the store (nix >= 2.35).
        builtins.replaceStrings from (map builtins.unsafeDiscardStringContext to) (builtins.readFile module)
      ))
    ];
  };
}
