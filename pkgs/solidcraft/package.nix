# solidcraft — SolidCraft: open-source parametric CAD (sketches, constraints,
# feature history, assemblies, STEP/mesh exchange, MCP for AI agents). Desktop
# app + headless CLI, built from the upstream tag.
#
# Same recipe as upstream's own flake (flake.nix at the source): cargoLock with
# no git dependencies (egui is vendored in-tree under vendor/), the GUI stack on
# LD_LIBRARY_PATH via a wrapper, and zenity as the file-dialog fallback. egui is
# path-patched to the vendored copy, so no outputHashes are needed.
{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  makeWrapper,
  zenity,
  zstd,
  wayland,
  wayland-scanner,
  libxkbcommon,
  libglvnd,
  vulkan-loader,
  dbus,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  libxrender,
  libxext,
  libxcb,
  autoAddDriverRunpath,
}: let
  # Version matches the upstream [workspace.package] version at this tag (v0.51.2).
  version = "0.51.2";

  isLinux = stdenv.hostPlatform.isLinux;

  appId = "io.tangencylabs.solidcraft";

  # Libraries the binaries dlopen() at run time (upstream flake.nix): winit opens
  # the window by dlopen'ing the Wayland client libraries, wgpu renders through
  # the EGL loader (libglvnd) and the Vulkan loader, and rfd's file dialogs reach
  # xdg-desktop-portal through libdbus. No RPATH points at them, hence the wrapper.
  runtimeLibs = lib.optionals isLinux [
    libxkbcommon
    wayland
    libglvnd
    vulkan-loader
    dbus
    libx11
    libxcursor
    libxi
    libxrandr
    libxrender
    libxext
    libxcb
  ];
in
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "solidcraft";
    inherit version;

    src = fetchFromGitHub {
      owner = "tangency-labs";
      repo = "solidcraft";
      rev = "v${version}";
      hash = "sha256-nZjv/4FoUeEh8wygN6rF+8m+BMkszxNiLWd/ONqAMvk=";
    };

    cargoLock = {
      lockFile = "${finalAttrs.src}/Cargo.lock";
    };

    # Both binaries, as the other Linux distributions install them
    # (upstream flake.nix; CLI draws the same packaging icons).
    cargoBuildFlags = [
      "--locked"
      "-p"
      "solidcraft"
      "-p"
      "solidcraft-cli"
    ];
    cargoInstallFlags = [
      "-p"
      "solidcraft"
      "-p"
      "solidcraft-cli"
    ];

    # `cargo xtask ci` is the test gate (it wants a wasm target and a GPU); the
    # sandbox has neither.
    doCheck = false;

    strictDeps = true;

    nativeBuildInputs =
      [
        pkg-config
      ]
      ++ lib.optionals isLinux [
        makeWrapper
        wayland-scanner
      ]
      ++ lib.optionals (isLinux && autoAddDriverRunpath != null) [autoAddDriverRunpath];

    # zstd is used by the native-format import crates; pkg-config lets them link
    # the system zstd instead of building it (upstream flake.nix).
    buildInputs = lib.optionals isLinux runtimeLibs ++ [zstd];

    postInstall = lib.optionalString isLinux ''
      install -Dm644 assets/platforms/linux/${appId}.desktop \
        $out/share/applications/${appId}.desktop
      install -Dm644 assets/platforms/linux/${appId}.workshop-links.desktop \
        $out/share/applications/${appId}.workshop-links.desktop
      install -Dm644 assets/platforms/linux/${appId}.mime.xml \
        $out/share/mime/packages/${appId}.xml
      install -d $out/share/metainfo
      substitute assets/platforms/linux/${appId}.metainfo.xml.in \
        $out/share/metainfo/${appId}.metainfo.xml \
        --subst-var-by VERSION ${version} \
        --subst-var-by DATE 1970-01-01
      for size in 16 24 32 48 64 128 256 512; do
        icon=$out/share/icons/hicolor/''${size}x''${size}/apps/${appId}.png
        mkdir -p "$(dirname "$icon")"
        cp assets/icons/app/linux/exports/hicolor/''${size}x''${size}/apps/${appId}.png "$icon" >/dev/null
      done

      doc=$out/share/doc/solidcraft
      install -Dm644 -t "$doc" README.md LICENSE-MIT LICENSE-APACHE NOTICE

      # The app reaches the window through dlopen'd libraries, so the packaged
      # binary needs the same LD_LIBRARY_PATH the upstream dev shell exports.
      # File dialogs go through the desktop portal and fall back to zenity
      # without one (#2177), so zenity comes along, after the system's own on
      # PATH (upstream flake.nix).
      for bin in $out/bin/solidcraft $out/bin/solidcraft-cli; do
        wrapProgram "$bin" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
          --suffix PATH : "${lib.makeBinPath [zenity]}" \
          --set-default XDG_DATA_DIRS /usr/local/share:/usr/share \
          --prefix XDG_DATA_DIRS : "$out/share"
      done
    '';

    passthru = {
      inherit runtimeLibs;
      updateScript = ["nix-update" "--flake" "solidcraft"];
    };

    meta = {
      description = "Open-source parametric CAD: sketches, constraints and editable feature history";
      longDescription = ''
        SolidCraft is a Rust-native parametric 3D CAD app: constrained sketches,
        extrudes and revolves, an editable feature timeline with named parameters,
        assemblies and joints, and STEP and mesh import/export. An MCP server lets
        an AI agent run modeling commands, measure geometry and export files.
      '';
      homepage = "https://solidcraft.io";
      license = with lib.licenses; [
        mit
        asl20
      ];
      maintainers = [
        {
          name = "Guillaume ASSIER";
          github = "GuillaumeASSIER";
        }
      ];
      platforms = lib.platforms.linux ++ lib.platforms.darwin;
      mainProgram = "solidcraft";
    };
  })
