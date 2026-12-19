{ home-assistant-custom-components, nix-update-script }:

home-assistant-custom-components.xiaomi_miot.overridePythonAttrs (old: rec {
  version = "1.1.6-unstable-2026-12-19";

  src = old.src.override {
    rev = "2d59c1ea1565458c96837a52d3cd10c04af677f3";
    hash = "sha256-Vb9+b+bsU18CNUwQSOawsRHcsaNCvEljXNRlpJceT2U=";
  };

  passthru = (old.passthru or { }) // {
    enable = true;
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
  };

  meta = (old.meta or { }) // {
    changelog = "https://github.com/al-one/hass-xiaomi-miot/releases/tag/v${version}";
  };
})
