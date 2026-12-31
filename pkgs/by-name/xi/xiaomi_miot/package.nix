{ home-assistant-custom-components, nix-update-script }:

home-assistant-custom-components.xiaomi_miot.overridePythonAttrs (old: rec {
  version = "1.1.6-unstable-2026-12-30";

  src = old.src.override {
    rev = "10f3979cb551d2c85973912247502170a81d569e";
    hash = "sha256-0J/m0ffCfGIcqSAAIsTaKGf7m1EHZmPh8rG+cpVQMTA=";
  };

  passthru = (old.passthru or { }) // {
    enable = true;
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
  };

  meta = (old.meta or { }) // {
    changelog = "https://github.com/al-one/hass-xiaomi-miot/releases/tag/v${version}";
  };
})
