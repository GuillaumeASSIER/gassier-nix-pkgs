{
  lib,
  appimageTools,
  fetchurl,
  libnotify,
  libappindicator-gtk3,
  libsecret,
  libva,
  pulseaudio,
}: let
  version = "2.3.12";
  # Official stable AppImage from the GitHub release; the SHA-512 is published
  # next to the file in that release's latest-linux.yml (field sha512).
  # Install the binary in the read-only store: the app then never self-updates
  # and reports that updates come from the package manager.
  appimage = fetchurl {
    url = "https://github.com/lobehub/lobehub/releases/download/v${version}/LobeHub-${version}.AppImage";
    hash = "sha512-nDjW+BydbWxR/1SQObom/dDoeM5tzOOnmGU0MYrbnWg/m/WSw1EqvNiXjNxDnMhNlGcvKysPjbbHSNLY+zVs4Q==";
  };
  extracted = appimageTools.extract {
    pname = "lobehub-desktop";
    inherit version;
    src = appimage;
  };
in
  appimageTools.wrapType2 {
    pname = "lobehub-desktop";
    inherit version;
    src = appimage;

    extraPkgs = pkgs':
      with pkgs'; [
        # dlopen'ed by Electron/Chromium at runtime: notifications, tray icon,
        # keyring, hardware video decoding, audio on non-PipeWire systems.
        libnotify
        libappindicator-gtk3
        libsecret
        libva
        pulseaudio
      ];

    extraInstallCommands = ''
      # Menu entry and hicolor icon shipped in the AppImage. The upstream Exec
      # (AppRun --no-sandbox %U) is rewritten to our wrapper binary, which
      # still goes through the AppRun (it probes user namespaces with
      # `unshare -Ur` and falls back to --no-sandbox only when needed). %U is
      # kept: the entry also handles the lobehub:// scheme.
      install -Dm644 \
        ${extracted}/lobehub-desktop.desktop \
        $out/share/applications/lobehub-desktop.desktop
      substituteInPlace \
        $out/share/applications/lobehub-desktop.desktop \
        --replace-fail 'Exec=AppRun --no-sandbox %U' 'Exec=lobehub-desktop %U'
      install -Dm644 \
        ${extracted}/usr/share/icons/hicolor/514x514/apps/lobehub-desktop.png \
        $out/share/icons/hicolor/514x514/apps/lobehub-desktop.png
    '';

    meta = {
      description = "LobeHub (formerly LobeChat) desktop application: AI agents, chat and knowledge base";
      homepage = "https://lobehub.com";
      changelog = "https://github.com/lobehub/lobehub/releases";
      # LobeHub Community License (source-available, not OSI).
      license = lib.licenses.unfree;
      sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
      maintainers = [
        {
          name = "Guillaume ASSIER";
          github = "GuillaumeASSIER";
        }
      ];
      platforms = ["x86_64-linux"];
      mainProgram = "lobehub-desktop";
    };
  }
