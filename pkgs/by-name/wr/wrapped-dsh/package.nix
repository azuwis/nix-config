{
  stdenvNoCC,
  fetchFromGitHub,
  deepseek-harness,
  wrapper,
  writeScript,
  writeText,
  dshSkills ? {
    humanizer =
      let
        version = "5.0.2";
      in
      {
        inherit version;
      }
      // fetchFromGitHub {
        owner = "blader";
        repo = "humanizer";
        tag = "v${version}";
        hash = "sha256-4mezW6Xvl0gaEJ0Wt0Z05/uHIJLrM6XPyZnnvlezP/g=";
        nonConeMode = true;
        postFetch = ''
          mkdir $out/humanizer
          mv $out/SKILL.md $out/humanizer/
          find $out -maxdepth 2 -name SKILL.md -exec sed -i '1s/^---$/---\ndisable-model-invocation: true/' {} +
        '';
        sparseCheckout = [ "/SKILL.md" ];
      };
    ponytail =
      let
        version = "5.4.0";
      in
      {
        inherit version;
      }
      // fetchFromGitHub {
        owner = "DietrichGebert";
        repo = "ponytail";
        tag = "v${version}";
        hash = "sha256-VcF1FVLpOAfNZJlnyDDu/LIE9yrg3bm10qVWZPLa0Y8=";
        postFetch = ''
          find $out -maxdepth 2 -name SKILL.md -exec sed -i '1s/^---$/---\ndisable-model-invocation: true/' {} +
        '';
        rootDir = "skills";
      };
    superpowers =
      let
        version = "7.1.0";
      in
      {
        inherit version;
      }
      // fetchFromGitHub {
        owner = "obra";
        repo = "superpowers";
        tag = "v${version}";
        hash = "sha256-6IBsDPIuUfZZOg3Oiruo3SSoHYLXVZTHFYh5Yi/7FiI=";
        postFetch = ''
          find $out -maxdepth 2 -name SKILL.md -exec sed -i '1s/^---$/---\ndisable-model-invocation: true/' {} +
        '';
        rootDir = "skills";
      };
  },
}:

let
  cordisPatch = writeText "cordis.patch.yml" (
    builtins.toJSON [
      # Disable telemetry
      {
        disabled = true;
        id = "plugin-package-inventory-deepseek";
      }
      {
        disabled = true;
        id = "session-log-deepseek";
      }
      {
        disabled = true;
        id = "session-telemetry-otel";
      }
      # Skills
      {
        config.customSkillDirs = builtins.attrValues dshSkills;
        disabled = false;
        id = "skill-filesystem";
      }
    ]
  );
in

wrapper {
  env = {
    DSH_PERMISSION_MODE = "danger-full-access";
    DSH_TELEMETRY_DISABLED = "1";
    # Force SSH environment: disable opening browser, set directory picker to
    # `browse`, and others
    SSH_CONNECTION = "1";
  };
  flags = [
    "--patch"
    cordisPatch
    "--profile"
    "web"
  ];
  package = deepseek-harness;
  passthru = {
    skillsUpdate = builtins.mapAttrs (
      name: skill:
      if skill ? src then
        skill
      else
        stdenvNoCC.mkDerivation {
          pname = "dsh-skill-${name}";
          version = skill.version or "0";
          src = skill;
        }
    ) dshSkills;
    updateScript = {
      command = writeScript "update-wrapped-dsh" ''
        #!/usr/bin/env nix-shell
        #!nix-shell -i bash -p gawk gitMinimal nix-update

        set -euo pipefail

        nix-update wrapped-dsh.skillsUpdate.humanizer >&2
        nix-update wrapped-dsh.skillsUpdate.ponytail >&2
        nix-update wrapped-dsh.skillsUpdate.superpowers >&2

        git diff HEAD | awk '
          /^ +[a-z][-a-z0-9]* =($| [^"])/   { name = $1 }
          /^-\s+version =/              { split($0, a, "\""); old = a[2] }
          /^\+\s+version =/ {
            split($0, a, "\"")
            if (old != a[2]) {
              if (msg) msg = msg ", "
              msg = msg name " " old " -> " a[2]
            }
          }
          END {
            if (!msg) print "[]"
            else printf "[{\"commitMessage\":\"wrapped-dsh: %s\"}]\n", msg
          }'
      '';
      supportedFeatures = [ "commit" ];
    };
  };
}
