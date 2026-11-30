{
  callPackage,
  craft-fonts,
  fetchFromGitHub,
}: let
  # The interface-translation catalogs embedded at build time by
  # crates/ui-egui/build.rs (CRAFT_I18N_DIR); the checkout SHA is the one
  # recorded in the upstream source's craft-i18n.rev file at this tag.
  craft-i18n = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-i18n";
    rev = "866aff71dd63d8369eb100b9c432b5af1400c22a";
    hash = "sha256-QJOvvvch76mGULeU9SDe9MA31TKH3DiiwfzOaDLZK3E=";
  };
in
  callPackage ./package.nix {inherit craft-fonts craft-i18n;}
