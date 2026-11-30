# pdfcraft — PdfCraft: open-source PDF workbench (read, organize, combine, split
# and secure PDFs; desktop app + headless CLI/MCP server), built from the upstream tag.
#
# Same recipe as upstream's own release packaging (packaging/linux/package.sh):
# `cargo build --release --locked -p pdfcraft -p pdfcraft-cli`, CJK/Japanese fonts
# from storytold/craft-fonts embedded via CRAFT_FONTS_DIR, interface translations
# from storytold/craft-i18n embedded via CRAFT_I18N_DIR (the SHA in craft-i18n.rev),
# and the OCR models shipped in share/pdfcraft/models (fetched by `cargo xtask models`
# upstream; downloaded here as fixed outputs with the SHA-256 from ATTRIBUTION.toml).
#
# Dependencies are vendored with fetchCargoVendor rather than cargoLock +
# outputHashes: the lock resolves winprint 0.2.1 from two different git revisions,
# which outputHashes cannot express (its keys are name-version pairs).
{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchurl,
  pkg-config,
  cmake,
  makeWrapper,
  wayland,
  wayland-scanner,
  libxkbcommon,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  vulkan-loader,
  desktop-file-utils,
  appstream,
  autoAddDriverRunpath,
  craft-fonts,
  craft-i18n,
}: let
  # Version matches the upstream [workspace.package] version at this tag (v0.22.0).
  version = "0.22.0";

  isLinux = stdenv.hostPlatform.isLinux;

  appId = "ai.storyteller.pdfcraft";

  # Libraries the binaries dlopen() at run time (winit loads libxkbcommon/libxcb,
  # wgpu the Vulkan loader). No RPATH points at them, hence the wrapper below.
  runtimeLibs = lib.optionals isLinux [
    libxkbcommon
    wayland
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    vulkan-loader
  ];

  # Cargo validates every [patch.crates-io] entry against its patched source,
  # but the fork revs for some entries no longer contain those crates. The lock
  # records them as unused ([[patch.unused]] markers): drop those entries from
  # Cargo.toml and the markers from Cargo.lock, so cargo --locked and the
  # vendoring consistency check pass.
  patchUnusedPatches = ''
    while IFS= read -r unused; do
      sed -i "/^$unused = /d" Cargo.toml
    done < <(awk '/^\[\[patch\.unused\]\]/{f=1;next} /^\[/{f=0} f && /^name = /{gsub(/"/,"",$3); print $3}' Cargo.lock)
    awk '/^\[\[patch\.unused\]\]/{f=1;next} /^\[/{f=0} !f' Cargo.lock > Cargo.lock.tmp
    mv Cargo.lock.tmp Cargo.lock
  '';

  # The Scan & OCR models (`cargo xtask models` upstream), from ATTRIBUTION.toml.
  ocrModels = [
    (fetchurl {
      name = "text-detection.onnx";
      url = "https://ocrs-models.s3-accelerate.amazonaws.com/text-detection.onnx";
      hash = "sha256-qReyPb2VJLRl336SJkGz/ymBYj303tWgI0AE7y/ufP4=";
    })
    (fetchurl {
      name = "text-recognition.onnx";
      url = "https://ocrs-models.s3-accelerate.amazonaws.com/text-recognition.onnx";
      hash = "sha256-hsFFwu25bIyu1bHruPRNcGQIkiIRRRwwnGJRV91gYcU=";
    })
  ];
in
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "pdfcraft";
    inherit version;

    src = fetchFromGitHub {
      owner = "storytold";
      repo = "pdfcraft";
      rev = "v${version}";
      hash = "sha256-6v1x0XPMBkeZfQviH0S9V1KG3jFNCbAAtFHkugtWZ2g=";
    };

    cargoDeps = rustPlatform.fetchCargoVendor {
      inherit (finalAttrs) pname version src;
      # Same patching as postPatch below, applied to the tree the vendor is
      # built from, so the vendored Cargo.lock matches the build tree's
      # (postUnpack runs before the cd into the source root; patch in a
      # subshell so the unpack phase's own post-processing keeps its cwd).
      postUnpack = ''
        (
          cd "$sourceRoot"
          ${patchUnusedPatches}
        )
      '';
      hash = "sha256-IOCMlAb5y8eTO60jL+lJHuLDCTsfKBpBxmx6jyUEQSY=";
    };

    # Drop the [patch.crates-io] entries the lock itself records as unused
    # ([[patch.unused]] markers): cargo validates every patch entry against
    # its source, and the pinned fork revs for those crates no longer contain
    # them (egui_demo_lib, ...). Applied to Cargo.toml and the lock together
    # so cargo --locked and the vendoring consistency check stay in sync.
    postPatch = patchUnusedPatches;

    # Both binaries, as the upstream .deb/.rpm install them.
    cargoBuildFlags = [
      "--locked"
      "-p"
      "pdfcraft"
      "-p"
      "pdfcraft-cli"
    ];

    # Upstream `cargo xtask ci` runs `cargo test --workspace`; sandbox-incompatible tests
    # (corpus download, GPU adapter) skip themselves.
    cargoTestFlags = ["--workspace"];
    doCheck = false;

    # PdfCraft signs its PDFs with aws-lc-rs (aws-lc-sys 0.46). The nixpkgs cargo
    # hooks force system libraries (AWS_LC_SYS_USE_SYSTEM=1), but no compatible
    # system aws-lc exists; build the vendored aws-lc from source instead, like
    # upstream's own release packaging does (cmake builder + bindgen).
    dontCargoUseSystemLibs = true;

    env = {
      CRAFT_FONTS_DIR = toString craft-fonts;
      # A malformed font input must fail the build rather than silently ship without glyphs.
      CRAFT_FONTS_REQUIRED = "1";
      CRAFT_I18N_DIR = toString craft-i18n;
      # Same for the translation catalogs: fail the build if the input is invalid.
      CRAFT_I18N_REQUIRED = "1";
      AWS_LC_SYS_CMAKE_BUILDER = "1";
    };

    strictDeps = true;

    nativeBuildInputs =
      [
        pkg-config
        cmake
        rustPlatform.bindgenHook
      ]
      ++ lib.optionals isLinux [
        makeWrapper
        wayland-scanner
        desktop-file-utils
        appstream
      ]
      ++ lib.optionals (isLinux && autoAddDriverRunpath != null) [autoAddDriverRunpath];

    buildInputs = lib.optionals isLinux runtimeLibs;

    postInstall = ''
      install -Dm644 packaging/linux/${appId}.desktop $out/share/applications/${appId}.desktop
      install -Dm644 packaging/linux/${appId}.mime.xml $out/share/mime/packages/${appId}.xml
      cp -r assets/app-icon/hicolor $out/share/icons/
      install -d $out/share/metainfo
      substitute packaging/linux/${appId}.metainfo.xml.in \
        $out/share/metainfo/${appId}.metainfo.xml \
        --subst-var-by VERSION ${version} \
        --subst-var-by DATE 1970-01-01

      # Scan & OCR models, staged where the app looks for them (upstream stages
      # them at <bin>/../share/pdfcraft/models, packaging/linux/package.sh).
      models=$out/share/pdfcraft/models
      install -d $models
      install -m644 -t $models ${lib.concatStringsSep " " ocrModels}
      install -m644 ATTRIBUTION.toml $models/ATTRIBUTION.toml

      doc=$out/share/doc/pdfcraft
      install -Dm644 -t "$doc" README.md LICENSE-MIT LICENSE-APACHE NOTICE

      desktop-file-validate $out/share/applications/${appId}.desktop
      XDG_CACHE_HOME=$TMPDIR/.cache appstreamcli validate --no-net \
        $out/share/metainfo/${appId}.metainfo.xml

      for bin in $out/bin/pdfcraft $out/bin/pdfcraft-cli; do
        wrapProgram "$bin" --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"
      done
    '';

    passthru = {
      inherit runtimeLibs;
      updateScript = ["nix-update" "--flake" "pdfcraft"];
    };

    meta = {
      description = "Open-source PDF workbench: read, organize, combine, split and secure PDFs";
      longDescription = ''
        PdfCraft is a native PDF workbench: faithful rendering, instant search,
        page organization, document assembly and splitting that keeps links, form
        fields, layers and bookmarks intact, incremental atomic saves, and
        encryption support from RC4 to AES-256. Ships with pdfcraft-cli, the
        headless CLI for scripts and agents.
      '';
      homepage = "https://getartcraft.com/apps/pdfcraft";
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
      mainProgram = "pdfcraft";
    };
  })
