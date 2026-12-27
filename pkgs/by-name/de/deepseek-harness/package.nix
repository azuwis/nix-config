{
  lib,
  stdenv,
  fetchFromGitHub,
  bashInteractive,
  callPackage,
  fetchPnpmDeps,
  makeBinaryWrapper,
  nodejs-slim_24,
  pnpmBuildHook,
  pnpmConfigHook,
  pnpm_11,
  python3,
  ripgrep,
  nix-update-script,
}:

let
  nodejs = nodejs-slim_24;
  pnpm = pnpm_11;
in

stdenv.mkDerivation (finalAttrs: {
  pname = "deepseek-harness";
  version = "0.3.0-rc.5";

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "deepseek-ai";
    repo = "deepseek-harness";
    tag = "dsh-v${finalAttrs.version}";
    hash = "sha256-ZppmBfP2VriI4YRq/1Pb+ZYw1OPzzq63HG1cwtFoY+k=";
    postCheckout = "git -C $out rev-parse HEAD > $out/.gitrev";
  };

  postPatch = ''
    # Optional codex/claude-code subagents, still installable with
    # `dsh plugin add`. Dropping them keeps their CLI binaries out of the build.
    # See also `pnpmWorkspaces` in pnpmDeps.
    rm -r packages/subagent/subagent-claude-code packages/subagent/subagent-codex
    # The experimental OAR provider's permission-mode e2e test imports the
    # claude-code test fixture removed above, so drop that test to keep the
    # host aggregate typecheck working.
    rm packages/experimental/subagent-oar/tests/permission-mode.e2e.ts
    substituteInPlace tsconfig.host.json \
      --replace-fail "    { \"path\": \"./packages/subagent/subagent-claude-code\" }," "" \
      --replace-fail "    { \"path\": \"./packages/subagent/subagent-codex\" }," ""

    # apps/cli/package.json still declares its dependencies with `workspace:`
    # ranges, so the resolver would treat this tree as a source checkout and
    # look for the removed subagent packages. Use the registry target for the
    # two optional subagent bundles instead.
    substituteInPlace packages/boot/plugin-manager/src/official-install-target.ts \
      --replace-fail \
        "  if (!source) return" \
        "  if (!source || ['@deepseek-ai/dsh-subagent-codex', '@deepseek-ai/dsh-subagent-claude-code'].includes(name)) return"

    substituteInPlace packages/terminal/terminal-bash/src/config.ts \
      --replace-fail \
        "export const DEFAULT_BASH_SHELL = '/bin/bash'" \
        "export const DEFAULT_BASH_SHELL = '${lib.getExe bashInteractive}'"

    # Use nixpkgs' rg instead of the binary @vscode/ripgrep ships.
    substituteInPlace packages/util/ripgrep/src/index.ts \
      --replace-fail \
        "(await import('@vscode/ripgrep')).rgPath" \
        "'${lib.getExe ripgrep}'"

    # node-addon-require-builtin does not recognize the internal getter in the
    # Node that nixpkgs builds. The wrapper always passes --expose-internals, so
    # use require() for the internals.
    substituteInPlace packages/boot/app-boot/src/profile-resolution/resolver.ts \
      --replace-fail \
        "const addon = require('node-addon-require-builtin') as { requireBuiltin(moduleId: string): unknown }" \
        "const addon = { requireBuiltin: (moduleId: string): unknown => require(moduleId) }"
  '';

  nativeBuildInputs = [
    nodejs.out # Plain nodejs would also pull in the unneeded .dev output
    pnpm
    pnpmConfigHook
    pnpmBuildHook
    makeBinaryWrapper
    python3
  ];

  preBuild = ''
    export DSH_CLIENT_COMMIT_HASH="$(< .gitrev)"
    rm .gitrev
  '';

  # The whole repo tree is the runtime: packages import each other by name
  # through the node_modules links, and plugin names in config files resolve
  # from ~/.dsh/profiles/node_modules, which dsh fills on startup.
  installPhase = ''
    runHook preInstall

    # Replace pnpmConfigHook's dev+prod strict node_modules with the
    # production-only flat one the shipped tree needs, restricted to the CLI's
    # dependency closure. --prod drops the dev dependencies, hoisting keeps
    # peer dependencies resolvable. Excluding the test-support workspaces keeps
    # their vitest/vite/esbuild dependencies out of the closure, but the
    # directory still has to stay in the tree for the frozen-lockfile check
    # against the root devDependencies. The reinstall also discards
    # pnpmConfigHook's patched shebangs, which is fine because nothing runs
    # node_modules/.bin.
    find . -name node_modules -type d -prune -exec rm -r {} +
    pnpm install --prod --offline --ignore-scripts --frozen-lockfile --shamefully-hoist \
      --filter '@deepseek-ai/dsh...' \
      --filter '!{packages/test-support/*}'

    # pnpm's bundled node-gyp needs the nixpkgs Node headers.
    export npm_config_nodedir=${nodejs}

    # pnpm rebuild does nothing unless the dependent project is named. The test
    # below fails if the addon is missing. build_from_source drops the prebuilds.
    npm_config_build_from_source=true pnpm --filter @deepseek-ai/dsh-subprocess-local rebuild node-pty
    test -f node_modules/node-pty/build/Release/pty.node

    # node-gyp left the Python path in node_modules/node-pty/build/. Dropping
    # it keeps python3 out of the closure, which disallowedReferences enforces.
    pty_build='node_modules/node-pty/build/!(Release)'
    (shopt -s extglob; rm -rf $pty_build) # syntax error when eval'd directly

    # Already replaced by nixpkgs' ripgrep in postPatch.
    rm -r node_modules/.pnpm/@vscode+ripgrep*

    # The profile resolver is patched to require() the internals, and
    # vendor/loader only falls back to the addon without --expose-internals,
    # which the wrapper always passes.
    rm -r node_modules/.pnpm/node-addon-require-builtin*

    # koffi's loader prefers the glibc build, so its musl copy is unused here.
    rm -rf node_modules/@koromix/koffi-*/musl_*

    # Prune the links any package removal leaves dangling.
    find . -xtype l -delete

    # Remove unnecessary files
    find . -type f \( -name '*.map' -o -name '*.tsbuildinfo' \) -delete

    # Remove non-deterministic files
    rm node_modules/{.modules.yaml,.pnpm-workspace-state-v1.json}

    mkdir -p $out/libexec/dsh
    cp -r . $out/libexec/dsh/

    # `dsh web` needs `--expose-internals`, or it dies with `--expose-internals
    # is required for HMR service`.
    makeBinaryWrapper ${lib.getExe nodejs} $out/bin/dsh \
      --add-flags "--expose-internals $out/libexec/dsh/apps/cli/lib/bin.js" \
      --prefix PATH : ${
        lib.makeBinPath [
          bashInteractive # dsh-bash-local execs a bare `bash`
          pnpm # `dsh plugin` execs a bare `pnpm`
        ]
      }

    runHook postInstall
  '';

  doInstallCheck = true;

  # Smoke the native addons the build never loads: a missing pty.node breaks
  # startup, a missing system.node breaks the first session write lease.
  installCheckPhase = ''
    (
      cd $out/libexec/dsh/packages/subprocess/subprocess-local
      SHELL_PATH="${stdenv.shell}" ${lib.getExe nodejs} --input-type=module -e '
        import pty from "node-pty";
        let out = "";
        const p = pty.spawn(process.env.SHELL_PATH, ["-c", "printf pty-ok"], {});
        p.onData((d) => (out += d));
        p.onExit(({ exitCode }) => {
          if (exitCode === 0 && out.includes("pty-ok")) return;
          console.error("pty check failed: exit " + exitCode + ", output " + JSON.stringify(out));
          process.exit(1);
        });
      '
    )

    # Import the way session-persistence-jsonl does, which also tests
    # platform-package resolution. A second lock on the same file must fail.
    (
      cd $out/libexec/dsh/packages/session/session-persistence-jsonl
      ${lib.getExe nodejs} --input-type=module -e '
        import { openSync } from "node:fs";
        import { tryLockExclusive } from "@deepseek-ai/node-addon-system/flock";
        const path = process.env.TMPDIR + "/dsh-flock-check";
        await tryLockExclusive(openSync(path, "w"));
        try {
          await tryLockExclusive(openSync(path, "w"));
          throw new Error("contender acquired the lock");
        } catch (error) {
          if (error.code !== "EAGAIN" && error.code !== "EWOULDBLOCK") throw error;
        }
      '
    )
  '';

  # The shipped tree runs no Python, so a surviving reference fails the build.
  disallowedReferences = [ python3 ];

  # The aggregate checks run extra TypeScript compilers that can exhaust small
  # builders and nearly double single-core gate time. An artifacts-only build
  # still type-checks package code and produces the same compiled output.
  pnpmBuildScript = "build:artifacts";
  pnpmBuildFlags = [
    "--profile"
    "official"
    "--stage-dsh-docs"
  ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    hash = "sha256-axq8igncgGuyBnnjjqHwwHep5erIREJzW8VN26XDDSM=";
    fetcherVersion = 4;
    # Fetch only the platforms in meta.platforms. pnpm applies these flags only
    # while `--force` is off, see prePnpmInstall.
    pnpmInstallFlags = [
      "--os=linux"
      "--os=darwin"
      "--cpu=x64"
      "--cpu=arm64"
      "--libc=glibc"
      # pnpm skips the libc check on Darwin and fetches linux-musl too. Listing
      # musl here gives Linux the same set, so the hash matches on both.
      "--libc=musl"
    ];
    # `!` excludes these optional subagents, so their CLI binaries never reach
    # the store. The main derivation's postPatch drops them from the built tree.
    pnpmWorkspaces = [
      "!@deepseek-ai/dsh-subagent-claude-code"
      "!@deepseek-ai/dsh-subagent-codex"
    ];
    # pnpm ignores --os/--cpu/--libc while `--force` is set, and fetchPnpmDeps
    # appends its own `--force` after pnpmInstallFlags. Shadow pnpm so
    # `install` gets `--force=false` as its last argument.
    prePnpmInstall = ''
      pnpm() {
        if [ "''${1-}" = install ]; then
          command pnpm "$@" --force=false
        else
          command pnpm "$@"
        fi
      }
    '';
  };

  passthru = {
    tests = lib.packagesFromDirectoryRecursive {
      callPackage =
        path: args: callPackage path (args // { deepseek-harness = finalAttrs.finalPackage; });
      directory = ./tests;
    };

    updateScript = nix-update-script {
      extraArgs = [
        "--version=unstable"
        "--version-regex=dsh-v([0-9.]+(?:-rc\\.[0-9]+)?)$"
      ];
    };

    withPlugins = callPackage ./plugins.nix { deepseek-harness = finalAttrs.finalPackage; };
  };

  meta = {
    description = "Open-source agent harness developed by DeepSeek AI";
    homepage = "https://github.com/deepseek-ai/deepseek-harness";
    changelog = "https://github.com/deepseek-ai/deepseek-harness/releases/tag/dsh-v${finalAttrs.version}";
    license = lib.licenses.mit;
    # The closure also ships prebuilt binaries from npm packages such as sharp,
    # koffi, sherpa-onnx, and the LibreOffice kit.
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode
    ];
    maintainers = [ ];
    mainProgram = "dsh";
    # Upstream's native-addon support matrix, mirrored by the `fetchPnpmDeps` flags above:
    # https://github.com/deepseek-ai/deepseek-harness/blob/master/native/system/docs/support-matrix.md
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
  };
})
