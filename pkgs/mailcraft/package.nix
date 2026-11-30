# mailcraft — MailCraft: free email client with the classic three-pane workflow
# (folders, date-grouped message list, reading pane, calendar and contacts),
# for IMAP/SMTP, Gmail, Microsoft 365, Exchange, JMAP and POP3. Desktop app +
# headless CLI, built from the upstream tag.
#
# Same recipe as upstream's own release packaging (packaging/linux/package.sh):
# `cargo build --release --locked -p mailcraft -p mailcraft-cli`. Shares the
# storytold/craft-libs crates with the Craft apps, pinned per rev in cargoLock
# outputHashes.
{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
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
  desktop-file-utils,
  appstream,
  autoAddDriverRunpath,
}: let
  # Version matches the upstream [workspace.package] version at this tag (v0.43.0).
  version = "0.43.0";

  isLinux = stdenv.hostPlatform.isLinux;

  appId = "io.github.zidan44.MailCraft";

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
in
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "mailcraft";
    inherit version;

    src = fetchFromGitHub {
      owner = "ZIDAN44";
      repo = "mailcraft";
      rev = "v${version}";
      hash = "sha256-PopDZs1H4OmgmY+FQwWHI2MFWq2vaFgpuyEdDaWJdlI=";
    };

    cargoLock = {
      lockFile = "${finalAttrs.src}/Cargo.lock";
      outputHashes = {
        # One entry per git checkout (keyed by a representative crate).
        "craft-atomic-0.1.0" = "sha256-ASkTYBXqD6B6Sey2UOMMtzAES5QhJB8icKCgOHAipbo=";
        "craft-ai-agents-0.1.0" = "sha256-d/tJzTJVVDsVtBvpILMF3+eEDGTt9BEp71b2bB8cn7Q=";
        "ecolor-0.37.0" = "sha256-0DbH55281NsLhu23fqLyFwWnRQZjv5/Rg7IOelza+7M=";
        "winit-0.30.13" = "sha256-+67bk7cqhM5VHqROL3PeghmhKJvlPIxhU73ay45vaxw=";
      };
    };

    # Both binaries, as the upstream .deb/.rpm install them.
    cargoBuildFlags = [
      "--locked"
      "-p"
      "mailcraft"
      "-p"
      "mailcraft-cli"
    ];

    # Upstream's test suite covers self-update end to end (it installs a package
    # with the system tool after a password prompt) and desktop-integration
    # behaviour that cannot run in the sandbox; skip during the package build.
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

    postInstall = let
      # "Send with MailCraft" entries for the file managers' menus for files
      # (issue #96), as the upstream package stages them.
      fileManagerEntries = ''
        install -Dm644 packaging/linux/file-managers/dolphin.desktop \
          $out/share/kio/servicemenus/${appId}.desktop
        install -Dm644 packaging/linux/file-managers/nemo.nemo_action \
          $out/share/nemo/actions/${appId}.nemo_action
        install -Dm644 packaging/linux/file-managers/file-manager-actions.desktop \
          $out/share/file-manager/actions/${appId}.desktop
      '';
    in
      lib.optionalString isLinux ''
        install -Dm644 packaging/linux/${appId}.desktop $out/share/applications/${appId}.desktop
        ${fileManagerEntries}
        cp -r assets/app-icon/hicolor $out/share/icons/
        install -d $out/share/metainfo
        substitute packaging/linux/${appId}.metainfo.xml.in \
          $out/share/metainfo/${appId}.metainfo.xml \
          --subst-var-by VERSION ${version} \
          --subst-var-by DATE 1970-01-01

        doc=$out/share/doc/mailcraft
        install -Dm644 -t "$doc" README.md LICENSE-MIT LICENSE-APACHE

        desktop-file-validate $out/share/applications/${appId}.desktop
        XDG_CACHE_HOME=$TMPDIR/.cache appstreamcli validate --no-net \
          $out/share/metainfo/${appId}.metainfo.xml

        for bin in $out/bin/mailcraft $out/bin/mailcraft-cli; do
          wrapProgram "$bin" --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"
        done
      '';

    passthru = {
      inherit runtimeLibs;
      updateScript = ["nix-update" "--flake" "mailcraft"];
    };

    meta = {
      description = "Free email client with a three-pane workflow, calendar and contacts";
      longDescription = ''
        MailCraft is a desktop email client for Gmail, Microsoft 365, Exchange
        and any IMAP, JMAP or POP3 account: folders, a date-grouped message list,
        a reading pane, and calendar and contacts beside it. Mail stays on your
        machine; no account, no telemetry.
      '';
      homepage = "https://mailcraft.dev";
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
      mainProgram = "mailcraft";
    };
  })
