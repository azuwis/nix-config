{
  lib,
  pen,
  deepseek-harness,
  wrapped-dsh,
  caladea,
  carlito,
  liberation_ttf,
  poppler-utils,
  python3,
  enableOffice ? false,
}:

let
  agentPackage =
    if enableOffice then
      wrapped-dsh.override {
        deepseek-harness = deepseek-harness.withPlugins [
          # The skill provider lives in the harness tree, so this row names its entry module.
          {
            id = "skill-office";
            name = "${deepseek-harness}/libexec/dsh/packages/skill/skill-office/lib/index.js";
          }
        ];
      }
    else
      wrapped-dsh;
in

pen {
  name = if enableOffice then "pen-dsh-office" else "pen-dsh";
  inherit agentPackage;
  extraPenPackages = lib.optionals enableOffice [
    # Metric-compatible Arial/Calibri/Cambria/Times
    caladea
    carlito
    liberation_ttf
    # pdftotext, pdftoppm
    poppler-utils
    # Office authoring libraries. `hiPrio` wins the `/bin/python3` collision
    # with pen's own `python3`, which buildEnv rejects outright.
    (lib.hiPrio (
      python3.withPackages (
        ps: with ps; [
          openpyxl
          pandas
          python-docx
          python-pptx
        ]
      )
    ))
  ];
  allowWrite = [
    "~/.dsh"
  ];
  penPorts = [ 3080 ];
}
