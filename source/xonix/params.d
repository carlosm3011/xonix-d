/**
 * Global parameters
 * 2026-01-24
 * carlos@xt6labs.io
 */

module xonix.params;

import std.random;

// Version and codename are generated from the git release tag by the Makefile
// (views/VERSION and views/CODENAME, see `make version`). Builds without them,
// e.g. a plain `dub build`, fall back to a development version.
static if (__traits(compiles, import("VERSION")))
    const string VERSION = import("VERSION");
else
    const string VERSION = "0.0.0-dev";

static if (__traits(compiles, import("CODENAME")))
    const string VERSION_NAME = import("CODENAME");
else
    const string VERSION_NAME = "development";

const int Width   = 960;
const int Height  = 600;
const int GWidth  = 96;
const int GHeight = 60;
const int HeightOffset = 50;
enum GameScene {STARTING, PLAYING, DYING, NEWLEVEL, GAMEOVER};

auto rnd = Random(42);

GameScene CurrentGameScene = GameScene.STARTING;
const int MaxLives = 10;
int       Lives    = MaxLives;