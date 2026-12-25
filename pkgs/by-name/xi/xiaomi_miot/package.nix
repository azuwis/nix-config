{ home-assistant-custom-components, nix-update-script }:

home-assistant-custom-components.xiaomi_miot.overridePythonAttrs (old: rec {
  version = "1.1.6-unstable-2026-12-25";

  src = old.src.override {
    rev = "aab0a99ce8c0a9cde1f4c003b64df8bc5a327846";
    hash = "sha256-356wQiWXslCjMp7izQ4l/ZkDVEz5qqXA6sglcQkPxTM=";
  };

  passthru = (old.passthru or { }) // {
    enable = true;
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
  };

  meta = (old.meta or { }) // {
    changelog = "https://github.com/al-one/hass-xiaomi-miot/releases/tag/v${version}";
  };
})
