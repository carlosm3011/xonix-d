# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

XONIX4: a Xonix-style arcade game written in D on top of raylib (via the `raylib-d` binding, `~>5.5.1`). It is the author's first sizeable D project. Many comments and commit messages are in Spanish. Tested on macOS (ARM) and Windows 11.

## Build & run

DUB project (`dub.json`, package name `xonix4`), built with LDC (`ldc2`). A `Makefile` wraps it for macOS and Linux:

```sh
make deps    # dub/ldc2 if missing (brew or apt), D packages, native raylib library
make         # build ./xonix4 (dub build --compiler=ldc2)
make run     # build and run
make clean   # build outputs, dist/ and views/; keeps the raylib library and .dub/
make version # version and codename this checkout builds as
make dist    # package binary + raylib + img/ + docs into dist/xonix4-<version>-<os>-<arch>.tar.gz
make help    # list targets
```

- The native raylib library must be present: `dub.json` links `-lraylib` with `-L.` and an rpath of `@executable_path/` (macOS) / `$ORIGIN` (Linux), so the raylib shared library (`libraylib*.dylib`, `.so`, or `raylib.dll`) is expected **in the repo root next to the binary**. These files are gitignored.
- `make raylib` runs `dub run raylib-d:install` at the `raylib-d` version pinned in `dub.selections.json`, so the library always matches the binding (5.5). Don't use Homebrew's raylib, which is 6.x: the binding and library versions must match.
- Run from the repo root: `GameStartScreen` loads `img/xonix-ascii.png` with a relative path.
- There are no tests or lint configuration. The `Build and release` workflow (`.github/workflows/release.yml`) builds macOS arm64 and Linux x86_64 packages on every pull request.

## Versions and releases

- **The git tag is the version.** Release tags are SemVer with a `v` prefix (`v0.4.0`, `v0.5.0-beta.1`). The tag's annotation message is the release **codename**. Older tags (`v0.1`, `v0.2`, `0.4b1`, `v0.4b2`) predate this scheme and are ignored.
- `make build` writes the version (`git describe`, no `v`) and codename to the gitignored `views/VERSION` and `views/CODENAME`. `params.d` reads them with `import(...)` and falls back to `0.0.0-dev` / `development` when they are missing (e.g. a plain `dub build`). Never hard-code a version in the source.
- Between tags the version looks like `0.4.0-3-gabc1234`, plus `-dirty` with uncommitted changes. With no release tag reachable, it's `0.0.0-dev+g<hash>`.
- **Releasing:** merge `claude-refactor` into `main` (PR), then on an up-to-date, clean `main`: `make release V=X.Y.Z NAME="Codename"`. This creates the annotated tag and pushes it. CI then builds both packages and publishes the GitHub Release (`vX.Y.Z - "Codename"`, notes generated from PRs; a `-suffix` makes it a pre-release).

## Architecture

`source/app.d` holds the raylib window and main loop (30 FPS). Every frame it dispatches on the global `CurrentGameScene` (`STARTING`, `PLAYING`, `DYING`; `NEWLEVEL` and `GAMEOVER` are declared but unused) to one of three scene objects:

- `GameStartScreen` (`gamestartscreen.d`): animated title; any key switches to `PLAYING`.
- `GameSequence` (`gamesequence.d`): owns the `Grid`, the `Player`, the enemy list, score and level. `XonixGameFrame()` handles input, updates the movers, draws and computes stats. At 75% coverage the level goes up and `XonixInitGame()` rebuilds everything. `XonixRebirth()` respawns after a death and decrements `Lives`.
- `GameDyingSequence` (`gamedyingsequence.d`): waits a few frames, then calls `XonixRebirth()` and goes back to `PLAYING`.

Global state lives in `params.d`: screen and grid dimensions (960x600 px mapped to a 96x60 cell grid, plus a 50 px status bar), `CurrentGameScene`, `Lives`, the seeded RNG `rnd` and the version strings. Scenes change by assigning `CurrentGameScene` directly from anywhere, for example `Grid.set` sets it to `DYING` on a collision.

### Grid model (`grid.d`)

The playfield is a `char[][]` indexed `grid[y][x]`. Each char is both state and render key (`textures.d` maps each one to a solid-color texture):

- `B`: blank (unclaimed)
- `C`: claimed/wall (the border starts as `C`)
- `P`: player resting on claimed ground
- `Q`: player trail while drawing into blank space
- `E`: enemy
- `X`: temporary flood-fill marker; `get()` also returns `X` for out-of-bounds cells

Movers (`mover.d` → `Player`, `Enemy`) write their `codeChar` directly into the grid and keep `lastStatus` so they can restore the cell they leave. Collisions are found through grid contents, not by comparing coordinates.

### Claiming territory (`player.d` + `Grid.floodFill2`)

The player is a two-state machine (`estado`): `P` on claimed ground and `Q` while drawing. While in `Q`, the player remembers the last trail cell with blanks on both sides (`WE` or `NS`) as the fill candidate. On returning to `C`, the trail `Q` becomes `C`, and `floodFill2` runs recursively on each side of the candidate, marking cells `X`. If the fill reaches an `E`, it sets `Grid.F = 0` to abort and reverts `X` to `B`. Otherwise the caller turns `X` into `C`. `F` must be reset to 1 before each fill.

### Known quirk

`Enemy.update` calls `mygrid.get`/`set` with `(ypos, xpos)`, but their signature is `(x, y)`. `Mover`'s constructor and `Player` index `grid[ypos][xpos]` directly. Check this before you change enemy movement or collision code.

## Ways of working (always follow)

These rules come from the repo owner and apply to every request. Milestones, issues and pull requests are managed on GitHub with `gh`.

1. **Plan before doing anything.** Present a plan and get approval before writing code, creating branches, or opening issues and milestones.
2. **Each large request gets a milestone.** "Large" means anything that needs more than one issue. Work that fits in a single PR is a single issue, but it still gets planned first.
3. **Milestones are planned too.** Present the breakdown of a milestone into issues for approval, then create the milestone and its issues.
4. **One temporary branch and one PR per issue.**
   - The current integration branch is `claude-refactor`. Branch from it and target it in PRs.
   - Branch names follow `<type>/<issue-number>-<slug>`, for example `fix/12-enemy-coords` or `feat/14-game-over`. Types: `feat`, `fix`, `refactor`, `docs`, `chore`.
   - The PR references its issue (`Closes #<n>`) and belongs to the milestone.
   - **Never merge without the owner's explicit approval.** Once approved, Claude merges the PR and deletes the temporary branch, both locally and on the remote.
   - After merging, close the issue explicitly with `gh issue close <n>`. `Closes #<n>` only closes an issue automatically when the PR merges into the default branch (`main`), and our PRs merge into `claude-refactor`.
5. **Releases need approval.** Never create or push a version tag, or publish a GitHub Release, without the owner's explicit approval of the version number and codename.
6. **Closing a milestone needs approval.** A milestone can close only after all its issues are done, and even then only with the owner's explicit approval.
