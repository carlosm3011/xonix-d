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
make clean   # build outputs only; keeps the raylib library and .dub/
make help    # list targets
```

- The native raylib library must be present: `dub.json` links `-lraylib` with `-L.` and an rpath of `@executable_path/` (macOS) / `$ORIGIN` (Linux), so the raylib shared library (`libraylib*.dylib`, `.so`, or `raylib.dll`) is expected **in the repo root next to the binary**. These files are gitignored.
- `make raylib` runs `dub run raylib-d:install` at the `raylib-d` version pinned in `dub.selections.json`, so the library always matches the binding (5.5). Don't use Homebrew's raylib, which is 6.x: the binding and library versions must match.
- Run from the repo root: `GameStartScreen` loads `img/xonix-ascii.png` with a relative path.
- There are no tests or lint configuration.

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
5. **Closing a milestone needs approval.** A milestone can close only after all its issues are done, and even then only with the owner's explicit approval.
