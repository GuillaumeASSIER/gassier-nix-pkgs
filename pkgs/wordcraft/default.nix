{
  callPackage,
  craft-fonts,
  fetchFromGitHub,
}: let
  # The interface-translation catalogs embedded at build time by
  # crates/ui-egui/build.rs (CRAFT_I18N_DIR), which also carries the proofing
  # language data (craft-proof); the checkout SHA is the one recorded in the
  # upstream source's craft-i18n.rev file at this tag.
  craft-i18n = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-i18n";
    rev = "02f5956811881daad9ea25c87501671b1e140a97";
    hash = "sha256-MjNf1dHIN4O6XhiqqzZd+hZG64CJPTJn7jluCg1xYdE=";
  };
in
  callPackage ./package.nix {inherit craft-fonts craft-i18n;}
