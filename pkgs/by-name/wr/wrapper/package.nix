{
  lib,
  makeBinaryWrapper,
  makeWrapper,
  runCommandLocal,
}:

{
  package,
  env ? { },
  flags ? [ ],
  passthru ? { },
  wrapper ? makeWrapper,
  wrapperArgs ? [ ],
}@args:

let
  hasMan = builtins.hasAttr "man" package;
  pos = builtins.unsafeGetAttrPos "package" args;
  makeWrapperArgs =
    lib.flatten (
      lib.mapAttrsToList (name: value: [
        "--set"
        name
        value
      ]) env
    )
    ++ (lib.flatten (
      map (f: [
        "--add-flag"
        f
      ]) flags
    ))
    ++ wrapperArgs;
in

runCommandLocal package.name
  (
    {
      # Do not `inherit (package) passthru`. Attributes such as updateScript
      # and withPlugins describe the unwrapped package, not this wrapper.
      inherit passthru;

      pname = lib.getName package;
      version = lib.getVersion package;

      outputs = [
        "out"
      ]
      ++ (lib.optional hasMan "man");

      nativeBuildInputs = [
        wrapper
      ];

      meta = (package.meta or { }) // {
        outputsToInstall = [
          "out"
        ]
        ++ (lib.optional hasMan "man");
      };
    }
    // lib.optionalAttrs (pos != null) {
      inherit pos;
    }
  )
  (
    ''
      mkdir -p "$out"
      for file in "${package}"/*; do
        basename=$(basename "$file")
        if [ "$basename" != "bin" ]; then
          ln -sv "$file" "$out/"
        fi
      done
      exe="${lib.getExe package}"
    ''
    + lib.optionalString (wrapper == makeWrapper) ''
      makeWrapper "$exe" "$out/bin/$(basename "$exe")" ${lib.escapeShellArgs makeWrapperArgs}
    ''
    + lib.optionalString (wrapper == makeBinaryWrapper) ''
      makeBinaryWrapper "$exe" "$out/bin/$(basename "$exe")" ${lib.escapeShellArgs makeWrapperArgs}
    ''
    + lib.optionalString hasMan ''
      ln -s ${package.man} "$man"
    ''
  )
