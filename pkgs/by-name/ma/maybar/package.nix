{
  lib,
  stdenv,
  fetchFromCodeberg,
  alsa-lib,
  bison,
  curl,
  fcft,
  flex,
  json_c,
  libmpdclient,
  libyaml,
  meson,
  ninja,
  pipewire,
  pixman,
  pkg-config,
  pulseaudio,
  scdoc,
  tllist,
  udev,
  wayland,
  wayland-protocols,
  wayland-scanner,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "maybar";
  version = "1.11.0-unstable-2026-12-06";

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromCodeberg {
    owner = "mathstuf";
    repo = "maybar";
    rev = "fa89ffd3cee9d1c2cd3bd062ba0ace218d8ace33";
    hash = "sha256-N7CyRKM890C2N24iD47ScUJMuGSoumUDBQZoMLS4XAQ=";
  };

  outputs = [
    "out"
    "man"
    "dev"
  ];

  depsBuildBuild = [ pkg-config ];

  nativeBuildInputs = [
    bison
    flex
    meson
    ninja
    pkg-config
    scdoc
    wayland-scanner
  ];

  buildInputs = [
    alsa-lib
    curl
    fcft
    json_c
    libmpdclient
    libyaml
    pipewire
    pixman
    pulseaudio
    tllist
    udev
    wayland
    wayland-protocols
  ];

  mesonBuildType = "release";

  mesonFlags = [
    (lib.mesonBool "werror" false)
  ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Modular status panel for Wayland";
    homepage = "https://codeberg.org/mathstuf/maybar";
    changelog = "https://codeberg.org/mathstuf/maybar/releases/tag/${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = [ ];
    mainProgram = "maybar";
    platforms = lib.platforms.linux;
  };
})
