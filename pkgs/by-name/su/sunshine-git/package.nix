{
  lib,
  boost186,
  nlohmann_json,
  nodejs,
  sunshine,
  nix-update-script,
  cudaSupport ? false,
}:

(sunshine.override {
  inherit cudaSupport;
  boost = boost186;
}).overrideAttrs
  (old: {
    pname = "sunshine-git";
    version = "2024.1211.191744-unstable-2024-12-11";

    src = old.src.override {
      tag = null;
      rev = "1543f584abf33adfa50731b2a84083c70faaa18d";
      hash = "sha256-KdIoaKr0rf144sJVgN/AvMIrKz/pOsI6qZ/v19BG9M8=";
    };

    patches = [ ];

    nativeBuildInputs = old.nativeBuildInputs ++ [ nodejs ];

    buildInputs = old.buildInputs ++ [ nlohmann_json ];

    cmakeFlags = old.cmakeFlags ++ [
      (lib.cmakeFeature "BOOST_USE_STATIC" "OFF")
      (lib.cmakeFeature "BUILD_DOCS" "OFF")
      (lib.cmakeFeature "CUDA_FAIL_ON_MISSING" "OFF")
    ];

    passthru = (old.passthru or { }) // {
      enable = false;
      updateScript = nix-update-script {
        extraArgs = [
          "--version"
          "branch"
          # "branch=42aec263058f2ab59502ea4b55aae27e46c81de6"
          # "branch=pull/2606/head"
        ];
      };
    };
  })
