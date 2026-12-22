{
  gemini-cli,
  wrapper,
  writeText,
  geminiSettings ? {
    general = {
      enableAutoUpdate = false;
      enableAutoUpdateNotification = false;
    };
    privacy.usageStatisticsEnabled = false;
  },
}:

let
  geminiSettingsJson = writeText "gemini-settings.json" (builtins.toJSON geminiSettings);
in

wrapper {
  env = {
    GEMINI_CLI_SYSTEM_SETTINGS_PATH = "${geminiSettingsJson}";
  };
  package = gemini-cli;
}
