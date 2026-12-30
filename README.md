# gassier-nix-pkgs

Personal Nix flake repository hosting custom packages based on the latest stable versions of various software.

## Available Packages

| Package | Version | Source |
| --- | --- | --- |
| godap | 2.12.2 | [Macmod/godap](https://github.com/Macmod/godap) |
| gitea-cli | 2.3.0 | [gitea/cli](https://gitea.com/gitea/cli) |
| mimo-code | 0.1.18 | [XiaomiMiMo/MiMo-Code](https://github.com/XiaomiMiMo/MiMo-Code) |
| murmure | 2.0.3 | [Kieierra/murmure](https://github.com/Kieirra/murmure) |
| torlink | 1.11.1 | [baairon/torlink](https://github.com/baairon/torlink) |
| ollama | 0.40.19 | [ollama/ollama](https://github.com/ollama/ollama) |
| stoat-desktop | 1.5.4 | [stoatchat/for-desktop](https://github.com/stoatchat/for-desktop) |
| mtplvcap | 1.6.2 | [puhitaku/mtplvcap](https://github.com/puhitaku/mtplvcap) |
| higgsfield | 1.2.3 | [higgsfield-ai/cli](https://github.com/higgsfield-ai/cli) |
| msgvault | 0.26.0 | [kenn-io/msgvault](https://github.com/kenn-io/msgvault) |
| lightcraft | 0.22.0 | [storytold/lightcraft](https://github.com/storytold/lightcraft) |
| photocraft | 0.23.1 | [storytold/photocraft](https://github.com/storytold/photocraft) |
| filmcraft | 0.21.0 | [storytold/filmcraft](https://github.com/storytold/filmcraft) |
| pdfcraft | 0.22.0 | [storytold/pdfcraft](https://github.com/storytold/pdfcraft) |
| mailcraft | 0.43.0 | [ZIDAN44/mailcraft](https://github.com/ZIDAN44/mailcraft) |
| solidcraft | 0.51.2 | [tangency-labs/solidcraft](https://github.com/tangency-labs/solidcraft) |
| wordcraft | 0.22.0 | [storytold/wordcraft](https://github.com/storytold/wordcraft) |
| zen-desktop | 0.31.1 | [irbis-sh/zen-desktop](https://github.com/irbis-sh/zen-desktop) |
| fluxer | 2026.1219.40327 | [fluxerapp/fluxer](https://github.com/fluxerapp/fluxer) |
| lobehub-desktop | 2.3.12 | [lobehub/lobehub](https://github.com/lobehub/lobehub) |
| discord-phoenix | 2.0.101989 | [NixOS/nixpkgs PR #600743](https://github.com/NixOS/nixpkgs/pull/600743) |

## Installation and Usage

### Via Nix flake

#### Direct Installation
```bash
nix profile install github:GuillaumeASSIER/gassier-nix-pkgs
```

#### Using in a NixOS Project

Add the flake to your NixOS configuration `flake.nix`:

```nix
{
  description = "My NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    gassier-nix-pkgs.url = "github:GuillaumeASSIER/gassier-nix-pkgs";
  };

  outputs = { self, nixpkgs, gassier-nix-pkgs }:
    {
      nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          ./configuration.nix
        ];
        specialArgs = {
          inherit gassier-nix-pkgs;
        };
      };
    };
}
```

Then in your `configuration.nix`:

```nix
{ config, pkgs, gassier-nix-pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    gassier-nix-pkgs.packages.${pkgs.system}.mimo-code
  ];
}
```

#### Local Build

```bash
# Build the default package (godap)
nix build

# Build a specific package
nix build .#mimo-code
nix build .#godap

# Run in an ephemeral environment
nix run .#mimo-code
```

### Development Environment

To work on the flake packages:

```bash
# Enter the devshell
nix develop

# Inside the devshell you have:
# - bun, nodejs
# - nix-update, nix-prefetch-git, nix-prefetch (for hash computation & updates)
```

## Dependency Updates

This repository uses **Renovate Bot** for automatic dependency updates.

### Renovate Configuration

The `renovate.json` file configures:
- **Weekly dependency updates**
- **Semantic commits** for changes
- **Auto-merge** for certain dependency types (TypeScript types, devDeps)
- **Security alerts** with specific labels
- **Intelligent dependency grouping**

Updates are proposed as automatic pull requests that you can review before merging.

## Adding New Packages

To add a new package:

1. Create a directory `pkgs/my-package/`
2. Create the files:
   - `default.nix` - entry point
   - `package.nix` - package definition
3. Update `flake.nix` to include the new package
4. Test with `nix build .#my-package`

## Project Structure

```
.
├── flake.nix              # Flake configuration
├── renovate.json          # Renovate Bot configuration
├── pkgs/
│   ├── godap/
│   │   ├── default.nix    # Package entry point
│   │   └── package.nix    # Package definition
│   ├── mimo-code/
│   │   ├── default.nix    # Package entry point
│   │   ├── package.nix    # Package definition
│   │   └── scripts/       # Upstream helper scripts (node_modules canonicalization)
│   └── oh-my-pi/
│       ├── default.nix    # Package entry point
│       ├── package.nix    # Package definition (prebuilt release binary)
│       ├── sources.json   # Version + per-platform asset hashes
│       └── update.py      # Regenerates sources.json from the latest release
├── README.md
├── LICENSE
└── .gitignore
```

## License

This repository is licensed under [Apache 2.0](LICENSE).

## Author

- **Guillaume ASSIER**
