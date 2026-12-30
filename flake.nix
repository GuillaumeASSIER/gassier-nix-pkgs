{
  description = "Guillaume ASSIER's Nix packages flake - Custom packages for fresh software";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  # Optional build input of lightcraft/photocraft/filmcraft: the CJK fonts their
  # crates/text build script embeds when CRAFT_FONTS_DIR is set (same pin as
  # upstream storytold/lightcraft flake.nix).
  inputs.craft-fonts = {
    url = "github:storytold/craft-fonts/b076417b5880bd4154bd22f00695b1d28c6bea83";
    flake = false;
  };

  outputs = {
    self,
    nixpkgs,
    craft-fonts,
  }: let
    systems = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
      # x86_64-darwin dropped: nixpkgs 26.11 no longer supports it.
    ];
    forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system);
    # discord-phoenix is unfree (Discord), allow only that package family;
    # the inner payload derivations keep the package pname, so a name
    # check covers them too.
    allowUnfree = pkg:
      builtins.elem (nixpkgs.lib.getName pkg) [
        "discord-phoenix"
        "discord-phoenix-canary"
        "discord-phoenix-development"
        "discord-phoenix-ptb"
        "discord-phoenix-stable"
        # lobehub-desktop: LobeHub Community License (Apache 2.0 with extra
        # restrictions), not an OSI licence, so it needs an explicit pass.
        "lobehub-desktop"
      ];
    pkgsFor = system:
      import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = allowUnfree;
      };
    # Extra arguments shared by the Rust craft apps (storytold): the CJK fonts
    # embedded at build time.
    craftArgs = system: {craft-fonts = craft-fonts;};
  in {
    packages = forAllSystems (system: let
      pkgs = pkgsFor system;
    in {
      godap = pkgs.callPackage ./pkgs/godap {};
      gitea-cli = pkgs.callPackage ./pkgs/gitea-cli {};
      mimo-code = pkgs.callPackage ./pkgs/mimo-code {};
      torlink = pkgs.callPackage ./pkgs/torlink {};
      murmure = pkgs.callPackage ./pkgs/murmure {};
      ollama = pkgs.callPackage ./pkgs/ollama {};
      stoat-desktop = pkgs.callPackage ./pkgs/stoat-desktop {};
      mtplvcap = pkgs.callPackage ./pkgs/mtplvcap {};
      higgsfield = pkgs.callPackage ./pkgs/higgsfield {};
      msgvault = pkgs.callPackage ./pkgs/msgvault {};
      lightcraft = pkgs.callPackage ./pkgs/lightcraft (craftArgs system);
      photocraft = pkgs.callPackage ./pkgs/photocraft (craftArgs system);
      filmcraft = pkgs.callPackage ./pkgs/filmcraft (craftArgs system);
      pdfcraft = pkgs.callPackage ./pkgs/pdfcraft (craftArgs system);
      mailcraft = pkgs.callPackage ./pkgs/mailcraft {};
      solidcraft = pkgs.callPackage ./pkgs/solidcraft {};
      wordcraft = pkgs.callPackage ./pkgs/wordcraft (craftArgs system);
      zen-desktop = pkgs.callPackage ./pkgs/zen-desktop {};
      fluxer = pkgs.callPackage ./pkgs/fluxer {};
      lobehub-desktop = pkgs.callPackage ./pkgs/lobehub {};
      discord-phoenix = pkgs.callPackage ./pkgs/discord-phoenix {};
      discord-phoenix-canary = pkgs.callPackage ./pkgs/discord-phoenix/canary.nix {
        discord-phoenix = self.packages.${system}.discord-phoenix;
      };
      discord-phoenix-development = pkgs.callPackage ./pkgs/discord-phoenix/development.nix {
        discord-phoenix = self.packages.${system}.discord-phoenix;
      };
      discord-phoenix-ptb = pkgs.callPackage ./pkgs/discord-phoenix/ptb.nix {
        discord-phoenix = self.packages.${system}.discord-phoenix;
      };
      discord-phoenix-stable = pkgs.callPackage ./pkgs/discord-phoenix/stable.nix {
        discord-phoenix = self.packages.${system}.discord-phoenix;
      };
      default = self.packages.${system}.godap;
    });

    devShells = forAllSystems (system: let
      pkgs = pkgsFor system;
    in {
      default = pkgs.mkShell {
        packages = with pkgs; [
          bun
          nodejs
          nix-update
          nix-prefetch-git
          nix-prefetch
        ];
      };
    });

    formatter = forAllSystems (system: (pkgsFor system).alejandra);

    overlays.default = final: prev: {
      godap = self.packages.${final.system}.godap;
      gitea-cli = self.packages.${final.system}.gitea-cli;
      mimo-code = self.packages.${final.system}.mimo-code;
      torlink = self.packages.${final.system}.torlink;
      murmure = self.packages.${final.system}.murmure;
      ollama = self.packages.${final.system}.ollama;
      stoat-desktop = self.packages.${final.system}.stoat-desktop;
      mtplvcap = self.packages.${final.system}.mtplvcap;
      higgsfield = self.packages.${final.system}.higgsfield;
      msgvault = self.packages.${final.system}.msgvault;
      lightcraft = self.packages.${final.system}.lightcraft;
      photocraft = self.packages.${final.system}.photocraft;
      filmcraft = self.packages.${final.system}.filmcraft;
      pdfcraft = self.packages.${final.system}.pdfcraft;
      mailcraft = self.packages.${final.system}.mailcraft;
      solidcraft = self.packages.${final.system}.solidcraft;
      wordcraft = self.packages.${final.system}.wordcraft;
      zen-desktop = self.packages.${final.system}.zen-desktop;
      fluxer = self.packages.${final.system}.fluxer;
      lobehub-desktop = self.packages.${final.system}.lobehub-desktop;
      discord-phoenix = self.packages.${final.system}.discord-phoenix;
      discord-phoenix-canary = self.packages.${final.system}.discord-phoenix-canary;
      discord-phoenix-development = self.packages.${final.system}.discord-phoenix-development;
      discord-phoenix-ptb = self.packages.${final.system}.discord-phoenix-ptb;
      discord-phoenix-stable = self.packages.${final.system}.discord-phoenix-stable;
    };
  };
}
