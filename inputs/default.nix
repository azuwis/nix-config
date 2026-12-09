# Update all inputs:
# nix-instantiate --strict --eval --argstr update all default.nix | nixfmt > lock.tmp
# mv lock.tmp lock.nix

# Update some inputs:
# nix-instantiate --strict --eval --argstr update "<input1> <input2> ..."
# Update all except some inputs:
# nix-instantiate --strict --eval --argstr update "all -<input1> -<input2> ..."
# Update some inputs to a specific revision:
# nix-instantiate --strict --eval --argstr update "<input1>=<rev>"
# Update all and set some inputs to a specific revision
# nix-instantiate --strict --eval --argstr update "all <input1>=<rev1> <input2>=<rev2> ..."

# Show:
# nix-instantiate --strict --eval --raw show.nix | column -s, -t

# Override input:
# NIXLOCK_OVERRIDE_<input1>="/home/user/src/<input1>" nix-build ...

# NOTE: Do not add `name` arg to fetchGit or fetchTarball, keep default name to
# `source`, which is special to nix. If changed, nix may copy inputs already in
# nix store when using `nix shell nixpkgs#foo` or similar commands
# https://github.com/NixOS/nix/issues/11228#issuecomment-2261087599

# `builtins.fetchGit` with `rev` skips `git fetch` when the rev is already
# cached, but still calls `git ls-remote --symref` when `ref` is not provided.
# Always pass `ref` in inputs.nix to avoid this.

{
  update ? "",
}:

let
  allLock = import ./lock.nix;
  argsToString =
    args:
    builtins.concatStringsSep " " (
      [ "{" ]
      ++ builtins.attrValues (
        builtins.mapAttrs (
          name: value:
          let
            valueString =
              if builtins.isBool value then
                if value then "true" else "false"
              else if builtins.isInt value then
                toString value
              else
                "\"${toString value}\"";
          in
          "${name}=${valueString};"
        ) args
      )
      ++ [ "}" ]
    );
  updateTargets = builtins.filter builtins.isString (builtins.split " " update);
  # Parse <input>=<rev> entries
  updateRevs = builtins.listToAttrs (
    builtins.concatMap (
      target:
      let
        parts = builtins.match "([^=]+)=(.+)" target;
      in
      if parts != null then
        [
          {
            name = builtins.elemAt parts 0;
            value = builtins.elemAt parts 1;
          }
        ]
      else
        [ ]
    ) updateTargets
  );
in

builtins.mapAttrs (
  name: input:
  let
    lock = allLock.${name} or { };
    isLocked =
      if lock == { } then
        false
      else if updateRevs ? ${name} then
        false
      else if builtins.elem name updateTargets then
        false
      else if builtins.elem "-${name}" updateTargets then
        true
      else if builtins.elem "all" updateTargets then
        input.freeze or false
      else
        true;
    fetchGitArgs = {
      # The default makes libgit2 look up the export-ignore attribute for every
      # path read, which dominates evaluation time for lazily read inputs.
      exportIgnore = false;
      shallow = true;
    }
    // removeAttrs input [
      "freeze"
      "type"
    ]
    // (
      if isLocked then
        removeAttrs lock [
          "lastModifiedDate"
          "outPath"
          "shortRev"
        ]
      else if updateRevs ? ${name} then
        { rev = updateRevs.${name}; }
      else
        { }
    );
    nixlockOverrideEnv = "NIXLOCK_OVERRIDE_${builtins.replaceStrings [ "-" ] [ "_" ] name}";
    replacement = builtins.getEnv nixlockOverrideEnv;
  in
  (if update == "" then input else { })
  // (
    if update == "" && replacement != "" then
      # https://github.com/andir/npins/blob/5eb1bde1898a3c32a3aacb36ae120897a58c9ed8/src/default.nix#L36
      # Override with a path defined in an environment variable.
      let
        # this turns the string into an actual Nix path (for both absolute and
        # relative paths)
        outPath =
          if builtins.substring 0 1 replacement == "/" then
            /. + replacement
          else
            /. + builtins.getEnv "PWD" + "/${replacement}";
      in
      lock
      //
        builtins.trace
          "Overriding path of \"${name}\" with \"${toString outPath}\" due to set ${nixlockOverrideEnv}"
          { inherit outPath; }
    else if isLocked then
      if update == "" then
        if input ? type && input.type == "git" then
          builtins.fetchGit fetchGitArgs
        else if builtins.getEnv "CI" == "true" then
          # CI starts with a cold git cache. A content-addressed tarball can be
          # substituted from the binary cache, which is faster.
          lock
          // {
            outPath = builtins.fetchTarball {
              url = input.url + "/archive/" + lock.rev + ".tar.gz";
              sha256 = lock.narHash;
            };
          }
        else
          builtins.fetchGit fetchGitArgs
      else
        lock
    else
      builtins.trace "[1;33m${name} = builtins.fetchGit ${argsToString fetchGitArgs}[0m" (
        builtins.fetchGit fetchGitArgs
      )
  )
) (import ./inputs.nix)
