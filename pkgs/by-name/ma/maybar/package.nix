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
  version = "1.11.0-unstable-2026-12-11";

  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromCodeberg {
    owner = "mathstuf";
    repo = "maybar";
    rev = "68074e16b92144020a95c35828c82db9f6914cee";
    hash = "sha256-NW/DCIKE11eOpgqxhCi/VXXi/x0Jowd0/DMzX+XumGU=";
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
