# AGENTS.md

Personal Nix flake repository hosting custom packages at their latest stable versions.

## Quick reference

```bash
# Build a package
nix build .#<pkg>

# Run without installing
nix run .#<pkg>

# Format code (alejandra)
nix fmt

# Validate the flake
nix flake check

# Enter devshell (provides nix-update, nix-prefetch, bun, nodejs)
nix develop
```

## Packages

| Package | Builder | Hashes to update on bump |
| --- | --- | --- |
| godap | `buildGoModule` | `src.hash`, `vendorHash` |
| gitea-cli | `buildGo127Module` | `src.hash`, `vendorHash` — hosted on gitea.com; `nix-update --flake gitea-cli` handles the Gitea forge (tag `vX.Y.Z`) |
| mimo-code | `stdenvNoCC` | `src.hash`, `node_modules.outputHash` |
| torlink | `buildNpmPackage` | `src.hash`, `npmDepsHash` |
| mtplvcap|`buildGoModule`|`src.hash`, `vendorHash`|
| ollama | `buildGo127Module` + CMake FetchContent | `src.hash`, `vendorHash`, and the `llamaCppSrc` tag/hash — bump the llama.cpp pin manually to the tag in upstream's `LLAMA_CPP_VERSION` file |
| murmure | prebuilt `.deb` | `src.hash` |
| fluxer | `appimageTools.wrapType2` (official stable AppImage) | `hash` — version + hash are also in the upstream feed: `curl -fsS https://pkgs.fluxer.com/desktop/stable/linux/x64/latest` |
| lobehub-desktop | `appimageTools.wrapType2` (official stable AppImage) | `hash` — version + hash are also in the upstream feed: `curl -fsSL https://github.com/lobehub/lobehub/releases/download/v<version>/latest-linux.yml` |
| stoat-desktop, higgsfield, msgvault | prebuilt release binaries | `src.hash` / `sources.json` (regenerate with `update.py`) |
| lightcraft, photocraft, filmcraft, pdfcraft | `rustPlatform.buildRustPackage` (storytold craft family) | `src.hash` + the git-dep `outputHashes` for the changed checkouts (one entry per git rev, keyed by a representative crate) — pdfcraft vendors deps with `fetchCargoVendor`, so it has a single `cargoDeps` hash; the craft-fonts flake input pin must match upstream's `craft-fonts-ref` |
| mailcraft | `rustPlatform.buildRustPackage` | `src.hash` + git-dep `outputHashes` |
| solidcraft | `rustPlatform.buildRustPackage` | `src.hash` only (no git deps: egui is vendored in-tree) |
| zen-desktop | wails app: `buildGoModule` (go_1_27) + nested `buildNpmPackage` frontend | `src.hash`, `vendorHash`, and the nested `frontend`'s `npmDepsHash` — the frontend hash must be fixed manually on bumps (nix-update cannot see it); version comes from the release tag, not `wails.json`, which lags |

## Bumping versions

### Method 1 — `nix-update` (preferred, fastest)

`nix-update` auto-detects the latest version, updates the `version` field, and recomputes all hashes. Available in the devshell.

```bash
nix develop

# Auto-detect latest GitHub release and bump:
nix-update --flake --version=unstable godap

# Bump to a specific version:
nix-update --flake godap 2.11.1

# Auto-commit the change:
nix-update --flake --commit --version=unstable godap
```

Works for all packages with a `passthru.updateScript` (godap, mimo-code, mtplvcap, murmure, stoat-desktop, torlink).

### Method 2 — Manual `lib.fakeHash` (fallback)

Use this when `nix-update` fails or for packages without an `updateScript`.

```bash
# 1. Edit pkgs/<pkg>/package.nix: set the new version AND all hashes to lib.fakeHash
#    e.g. for buildNpmPackage:
#      version = "1.4.0";
#      hash = lib.fakeHash;
#      npmDepsHash = lib.fakeHash;

# 2. Build — the error message reveals the correct hash:
nix build .#<pkg>
# → error: hash mismatch ... got: sha256-abc123...

# 3. Replace lib.fakeHash with the "got" hash, repeat for each hash field.

# 4. Once all hashes are correct, the build succeeds. Verify:
nix run .#<pkg> -- --version
```

Each `lib.fakeHash` in the file produces one error → one correct hash. Replace them one at a time, rebuilding after each.

### Method 3 — `nix run .#<pkg>.updateScript` (interactive)

Packages with `passthru.updateScript` support an interactive updater:

```bash
nix run .#godap.updateScript
```

This opens a shell script that downloads the new source, computes hashes, and stages a git commit.

### What to update after bumping

1. **package.nix** — version + hashes (done by `nix-update` automatically)
2. **README.md** — update the version in the "Available Packages" table

## Adding a new package

1. Create `pkgs/<name>/default.nix`:
   ```nix
   { callPackage }:
   callPackage ./package.nix { }
   ```
2. Create `pkgs/<name>/package.nix` — use an existing package as a template
3. Register in `flake.nix`:
   - Add `my-pkg = pkgs.callPackage ./pkgs/my-pkg {};` in the `packages` set
   - Add `my-pkg = self.packages.${final.system}.my-pkg;` in the `overlays.default` set
4. Add a row to the README "Available Packages" table
5. Test: `nix build .#my-pkg`

## Conventions

- **Language**: README, commit messages, and code comments in English.
- **Commits**: conventional-commit style (`feat:`, `fix:`, `chore:`). Examples: `feat: Adding torlink`, `chore: Bump mimo to 0.1.3`.
- **Formatting**: `alejandra` via `nix fmt` — run before committing.
- **Hashes**: always use SRI format (`sha256-...=`). Never use legacy base32 hashes.
- **Maintainer**: `Guillaume ASSIER` / `GuillaumeASSIER`.
- **Renovate Bot**: configured in `renovate.json` for automated dependency PRs.
