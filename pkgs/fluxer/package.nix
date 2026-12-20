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
  version = "2026.1219.40327";
  # Official stable AppImage from the upstream feed; the SHA-256 is published
  # next to the file (append `.sha256` to the URL). Install the binary in the
  # read-only store: the app then never self-updates and reports that updates
  # come from the package manager.
  appimage = fetchurl {
    url = "https://pkgs.fluxer.com/desktop/stable/linux/x64/${version}/appimage";
    hash = "sha256-/0U+t5iR0j08KxW6Aw9uZ1LoHj13bxxK16EZ1Z2xFSo=";
  };
  extracted = appimageTools.extract {
    pname = "fluxer";
    inherit version;
    src = appimage;
  };
in
  appimageTools.wrapType2 {
    pname = "fluxer";
    inherit version;
    src = appimage;

    extraPkgs = pkgs':
      with pkgs'; [
        # dlopen'ed by Electron/Chromium at runtime (see upstream
        # fluxer_desktop/PACKAGING.md): notifications, tray icon, keyring,
        # hardware video decoding, audio on non-PipeWire systems.
        libnotify
        libappindicator-gtk3
        libsecret
        libva
        pulseaudio
      ];

    extraInstallCommands = ''
      # Menu entry and hicolor icons shipped in the AppImage. The entry ID
      # app.fluxer.FluxerDesktop.desktop is the one the app expects: it only
      # registers the fluxer:// scheme handler if that entry exists. The
      # upstream Exec (AppRun, /opt/Fluxer/fluxer) is rewritten to our
      # wrapper binary.
      install -Dm644 \
        ${extracted}/app.fluxer.FluxerDesktop.desktop \
        $out/share/applications/app.fluxer.FluxerDesktop.desktop
      substituteInPlace \
        $out/share/applications/app.fluxer.FluxerDesktop.desktop \
        --replace-fail 'Exec=AppRun' 'Exec=fluxer' \
        --replace-fail '/opt/Fluxer/fluxer' 'fluxer'
      for size in 16x16 24x24 32x32 48x48 64x64 128x128 256x256 512x512; do
        install -Dm644 \
          ${extracted}/resources/icons/$size.png \
          $out/share/icons/hicolor/$size/apps/fluxer.png
      done
    '';

    meta = {
      description = "Free and open source instant messaging and VoIP chat app built for friends, groups, and communities";
      homepage = "https://github.com/fluxerapp/fluxer";
      changelog = "https://github.com/fluxerapp/fluxer/releases";
      license = lib.licenses.agpl3Only;
      sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
      maintainers = [
        {
          name = "Guillaume ASSIER";
          github = "GuillaumeASSIER";
        }
      ];
      platforms = ["x86_64-linux"];
      mainProgram = "fluxer";
    };
  }
