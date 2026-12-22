{
  pen,
  wrapped-pi,
}:

pen {
  name = "pen-pi";
  agentPackage = wrapped-pi;
  allowWrite = [
    "."
    "~/.pi"
  ];
}
