{
  pen,
  wrapped-codex,
}:

pen {
  name = "pen-codex";
  agentPackage = wrapped-codex;
  allowWrite = [
    "."
    "~/.codex"
  ];
}
