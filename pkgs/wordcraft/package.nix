# wordcraft — WordCraft: open-source, clean-room word processor in pure Rust
# (.docx, .odt, .doc, .rtf, ...; desktop app + headless CLI/MCP server), built
# from the upstream tag.
#
# Same recipe as upstream's own release packaging (packaging/linux/package.sh):
# `cargo build --release --locked -p wordcraft -p wordcraft-cli`, CJK/Japanese
# fonts from storytold/craft-fonts embedded via CRAFT_FONTS_DIR, interface
# translations and proofing language data from storytold/craft-i18n embedded
# via CRAFT_I18N_DIR (the SHA in craft-i18n.rev).
{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchgit,
  runCommand,
  pkg-config,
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
  dbus,
  zenity,
  espeak-ng,
  desktop-file-utils,
  appstream,
  autoAddDriverRunpath,
  craft-fonts,
  craft-i18n,
}: let
  # Version matches the upstream [workspace.package] version at this tag (v0.22.0).
  version = "0.22.0";

  isLinux = stdenv.hostPlatform.isLinux;

  appId = "ai.storyteller.wordcraft";

  # The storytold/harfbuzz fork whose harfbuzz-subset-sys crate compiles the
  # subsetter amalgamation at build time. Its build.rs reads
  # ../../src/harfbuzz-subset.cc from the repository root, which vendoring a
  # git dependency does not carry over (only the crate directory is vendored):
  # make the vendored crate self-contained instead (see cargoVendorDir).
  harfbuzzFork = fetchgit {
    url = "https://github.com/storytold/harfbuzz.git";
    rev = "f32ed1e548eaa8852bff47e49a90629a013a2faa";
    hash = "sha256-PlEbAy24wV10hgRVj5hNVA+x9f6nR6ltWKOPC2LTDZw=";
  };

  # Libraries the binaries dlopen() at run time (winit loads libxkbcommon/libxcb,
  # wgpu the Vulkan loader, rfd's xdg-desktop-portal file dialogs libdbus-1.so.3).
  # No RPATH points at them, hence the wrapper below.
  runtimeLibs = lib.optionals isLinux [
    libxkbcommon
    wayland
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    vulkan-loader
    dbus.lib
  ];

  # Programs the app starts or falls back to at run time: rfd's file-dialog
  # fallback when no xdg-desktop-portal is reachable, and Read Aloud's
  # speech engine (upstream deb/rpm recommend xdg-desktop-portal and
  # espeak-ng | speech-dispatcher).
  runtimePath = lib.makeBinPath (
    lib.optionals isLinux [
      zenity
      espeak-ng
    ]
  );
in
  rustPlatform.buildRustPackage (finalAttrs: let
    # Byte-identical to the lock shipped in the build tree (see postPatch), so
    # cargo's vendoring consistency check and --locked agree.
    patchedLock = runCommand "Cargo.lock" {} ''
      awk '/^\[\[patch\.unused\]\]/{f=1;next} /^\[/{f=0} !f' ${finalAttrs.src}/Cargo.lock > $out
    '';

    # One entry per git checkout (keyed by a representative crate), reused by
    # both cargoLock and the cargoVendorDir override below.
    lockOutputHashes = {
      "craft-0.1.0" = "sha256-YPzdZBHxMZPNNTE4yCFFj5LyaQ+ksRefSWIY3NUdnXA=";
      "craft-ai-agents-0.1.0" = "sha256-d/tJzTJVVDsVtBvpILMF3+eEDGTt9BEp71b2bB8cn7Q=";
      "craft-winprint-gdi-0.1.0" = "sha256-6nZHgbCnoPcZ3Ru5w0WwjRs0S3ijQxATnmqaugziw4A=";
      "ecolor-0.37.0" = "sha256-y3k1iY3lNWhnTwvw5uj19VlbIPrah6KV5rqjDcIdMuM=";
      "harfbuzz-subset-sys-0.1.0+harfbuzz-15.0.0" = "sha256-PlEbAy24wV10hgRVj5hNVA+x9f6nR6ltWKOPC2LTDZw=";
      "winprint-0.2.1" = "sha256-6Ncin447Hm7ZZyD+Zp0YxHy2fcX5PuOJ86fC0xyVFLY=";
      "winit-0.30.13" = "sha256-pFyvXTo39vKL6uA5MDnfqq50QzGSycoU5hv3jmmjXh8=";
    };
  in {
    pname = "wordcraft";
    inherit version;

    src = fetchFromGitHub {
      owner = "storytold";
      repo = "wordcraft";
      rev = "v${version}";
      hash = "sha256-HDwSACnbaGn5u6m+X6RrKP3XDKxQILS/DZaKz+P7qNY=";
    };

    # Sync the build-time lock with the vendoring lock above: drop the
    # [patch.crates-io] entries cargo would reject against the vendored sources
    # (only crates the lock actually resolves are vendored), then install the
    # patched lock.
    postPatch = ''
      # Cargo validates every [patch.crates-io] entry against the vendored
      # patch source, but only crates the lock actually resolves are vendored.
      # Drop the entries the lock records as unused (egui_demo_lib, ...).
      while IFS= read -r unused; do
        sed -i "/^$unused = /d" Cargo.toml
      done < <(awk '/^\[\[patch\.unused\]\]/{f=1;next} /^\[/{f=0} f && /^name = /{gsub(/"/,"",$3); print $3}' Cargo.lock)

      cp ${patchedLock} Cargo.lock
    '';

    cargoLock = {
      lockFile = patchedLock;
      outputHashes = lockOutputHashes;
    };

    # The vendored deps, with harfbuzz-subset-sys made self-contained. The
    # vendor dir symlinks each crate into its read-only fetch output, so the
    # crate's directory is replaced by a writable copy. The amalgamation's
    # quoted #includes (hb-*.cc, OT/, graph/) all resolve within the fork's
    # src/, which cc picks up relative to the compiled file's own directory.
    cargoDeps =
      (rustPlatform.importCargoLock {
        lockFile = patchedLock;
        outputHashes = lockOutputHashes;
      }).overrideAttrs (old: {
        buildCommand =
          (old.buildCommand or "")
          + ''
            crate=harfbuzz-subset-sys-0.1.0+harfbuzz-15.0.0
            target=$(readlink -f "$out/$crate")
            rm "$out/$crate"
            cp -rL "$target" "$out/$crate"
            chmod -R u+w "$out/$crate"
            sed -i "s|\"../../src/harfbuzz-subset.cc\"|\"${harfbuzzFork}/src/harfbuzz-subset.cc\"|" \
              "$out/$crate/build.rs"
          '';
      });

    # Both binaries, as the upstream .deb/.rpm install them.
    cargoBuildFlags = [
      "--locked"
      "-p"
      "wordcraft"
      "-p"
      "wordcraft-cli"
    ];

    # wordcraft-cli's man pages and shell completions, from its clap definition,
    # written by its man-and-completions example (upstream builds it in a
    # separate cargo invocation so its dev-dependencies' features don't unify
    # into the binaries, then runs it on the packaging tree). The same --target
    # as cargoBuildHook, so the example builds into the hook's target dir.
    postBuild = ''
      cargo build --release --locked -p wordcraft-cli --example man-and-completions \
        --target ${stdenv.targetPlatform.rust.rustcTargetSpec} --offline
    '';

    # Upstream `cargo xtask ci` runs `cargo test --workspace`; sandbox-incompatible tests
    # (corpus download, GPU adapter) skip themselves.
    cargoTestFlags = ["--workspace"];
    # Upstream's own test suite takes hours for this workspace; skip during the
    # package build (opt-in via override).
    doCheck = false;

    strictDeps = true;

    nativeBuildInputs =
      [
        pkg-config
      ]
      ++ lib.optionals isLinux [
        makeWrapper
        wayland-scanner
        desktop-file-utils
        appstream
      ]
      ++ lib.optionals (isLinux && autoAddDriverRunpath != null) [autoAddDriverRunpath];

    buildInputs = lib.optionals isLinux runtimeLibs;

    env = {
      CRAFT_FONTS_DIR = toString craft-fonts;
      # A malformed font input must fail the build rather than silently ship without glyphs.
      CRAFT_FONTS_REQUIRED = "1";
      CRAFT_I18N_DIR = toString craft-i18n;
      # Same for the translation catalogs (and the proofing language data they carry).
      CRAFT_I18N_REQUIRED = "1";
    };

    postInstall = ''
      install -Dm644 packaging/linux/${appId}.desktop $out/share/applications/${appId}.desktop
      install -Dm644 packaging/linux/${appId}.mime.xml $out/share/mime/packages/${appId}.xml
      cp -r assets/app-icon/hicolor $out/share/icons/
      # The metainfo template substitutes @VERSION@ and @DATE@ (upstream uses sed).
      install -d $out/share/metainfo
      sed -e "s/@VERSION@/${version}/g" -e "s/@DATE@/1970-01-01/g" \
        packaging/linux/${appId}.metainfo.xml.in \
        > $out/share/metainfo/${appId}.metainfo.xml

      # Man pages and shell completions, from the example built above (upstream
      # packaging/linux/package.sh).
      cliDocs=$TMPDIR/cli-docs
      target/${stdenv.targetPlatform.rust.cargoShortTarget}/release/examples/man-and-completions "$cliDocs"
      install -Dm644 -t $out/share/man/man1 "$cliDocs"/*.1
      install -Dm644 "$cliDocs"/wordcraft-cli.bash $out/share/bash-completion/completions/wordcraft-cli
      install -Dm644 "$cliDocs"/_wordcraft-cli $out/share/zsh/site-functions/_wordcraft-cli
      install -Dm644 "$cliDocs"/wordcraft-cli.fish $out/share/fish/vendor_completions.d/wordcraft-cli.fish

      doc=$out/share/doc/wordcraft
      install -Dm644 -t "$doc" README.md LICENSE-MIT LICENSE-APACHE NOTICE ATTRIBUTION.md

      desktop-file-validate $out/share/applications/${appId}.desktop
      XDG_CACHE_HOME=$TMPDIR/.cache appstreamcli validate --no-net \
        $out/share/metainfo/${appId}.metainfo.xml

      for bin in $out/bin/wordcraft $out/bin/wordcraft-cli; do
        wrapProgram "$bin" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
          --prefix PATH : "${runtimePath}"
      done
    '';

    passthru = {
      inherit runtimeLibs runtimePath;
      updateScript = ["nix-update" "--flake" "wordcraft"];
    };

    meta = {
      description = "Open-source, clean-room word processor in pure Rust";
      longDescription = ''
        WordCraft is a word processor that opens, edits and saves .docx, .odt,
        .doc, .rtf, .md, .html and .txt documents faithfully, with styles,
        fields, tables, tracked changes and spellcheck. Runs fully offline.
        Ships with wordcraft-cli, the headless converter, inspector and MCP
        server for scripts and agents.
      '';
      homepage = "https://getartcraft.com/apps/wordcraft";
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
      mainProgram = "wordcraft";
    };
  })
