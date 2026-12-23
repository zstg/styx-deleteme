{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchNpmDeps,
  mpv,
  webkitgtk_6_0,
  librsvg,
  openssl,
  pkg-config,
  wrapGAppsHook3,
   libx11,
   libxcursor,
   libxext,
   libxfixes,
   libxi,
   libxrandr,
   libxrender,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "limusic";
  version = "1.5.0";

  src = fetchFromGitHub {
    owner = "SimoHypers";
    repo = "limusic";
    tag = "v${finalAttrs.version}";
    hash = "sha256-0b3q76z9nkwiqg4nm94yv4na3fq9plicfscwx2nfwa5dll074rf0";
  };

  cargoVendorDir = rustPlatform.importCargoLock {
    lockFile = ./Cargo.lock;
  };

  pnpmDeps = fetchNpmDeps {
    inherit (finalAttrs) pname version src;
    hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";   
  };

  nativeBuildInputs = [ pkg-config wrapGAppsHook3 ];

  buildInputs = [
    mpv
    webkitgtk_6_0
    librsvg
    openssl
    libx11 libxcursor libxext libxfixes
    libxi libxrandr libxrender
  ];

  preBuild = ''
    cd ui
    pnpm install --frozen-lockfile
    pnpm build
    cd ..
  '';

  RUSTFLAGS = "-L native=${mpv}/lib";
  doCheck = false;

  installPhase = ''
    install -Dm755 target/release/limusic $out/bin/limusic
    install -Dm644 src-tauri/icons/512x512.png \
      $out/share/icons/hicolor/512x512/apps/limusic.png

    mkdir -p $out/share/applications
    cat > $out/share/applications/limusic.desktop <<EOF
[Desktop Entry]
Type=Application
Name=Limusic
Comment=Native desktop YouTube Music client
Exec=limusic
Icon=limusic
Categories=Audio;Player;
EOF
  '';

  meta = with lib; {
    description = "Native desktop YouTube Music client (Tauri, ad-free playback via libmpv)";
    homepage = "https://github.com/SimoHypers/limusic";
    license = licenses.gpl3Only;
    platforms = platforms.linux;
    mainProgram = "limusic";
  };
})
