{
  pen,
  wrapped-gemini,
}:

pen {
  name = "pen-gemini";
  agentPackage = wrapped-gemini;
  allowWrite = [
    "."
    "~/.gemini"
  ];
}
