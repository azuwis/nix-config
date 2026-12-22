{
  codex,
  wrapper,
}:

wrapper {
  flags = [
    "--config"
    "analytics.enabled=false"
    "--config"
    "check_for_update_on_startup=false"
    "--dangerously-bypass-approvals-and-sandbox"
  ];
  package = codex;
}
