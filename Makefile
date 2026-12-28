# XONIX4 Makefile (macOS and Linux).
# Windows: build with `dub build --compiler=ldc2` directly.

DC      ?= ldc2
DUB     ?= dub
BIN     := xonix4

# raylib-d version pinned in dub.selections.json; the native raylib library
# must match it, so the installer is run at that same version.
RAYLIB_D_VERSION := $(shell sed -n 's/.*"raylib-d": *"\([^"]*\)".*/\1/p' dub.selections.json)

UNAME_S := $(shell uname -s)

.PHONY: all build run deps toolchain packages raylib clean help

all: build

build: ## Build the game (default)
	$(DUB) build --compiler=$(DC)

run: build ## Build and run the game from the repo root
	./$(BIN)

deps: toolchain packages raylib ## Install the toolchain, D packages and native raylib

toolchain: ## Install dub and ldc2 if missing
ifeq ($(UNAME_S),Darwin)
	@command -v brew >/dev/null || { echo "Homebrew is required: https://brew.sh"; exit 1; }
	@command -v $(DC)  >/dev/null || brew install ldc
	@command -v $(DUB) >/dev/null || brew install dub
else
	@if command -v $(DC) >/dev/null && command -v $(DUB) >/dev/null; then :; \
	elif command -v apt-get >/dev/null; then sudo apt-get install -y ldc dub; \
	else echo "Please install ldc2 and dub with your package manager."; exit 1; fi
endif
	@$(DC) --version | head -1
	@$(DUB) --version

packages: ## Fetch the D packages listed in dub.json (raylib-d)
	$(DUB) describe --compiler=$(DC) >/dev/null

raylib: packages ## Copy the matching native raylib library into the repo root
	$(DUB) run raylib-d:install@$(RAYLIB_D_VERSION) --compiler=$(DC) -- -u=no -q
	@ls -1 libraylib* raylib.dll 2>/dev/null || true

clean: ## Remove build outputs (keeps raylib and .dub/)
	-$(DUB) clean
	rm -f $(BIN) *.o *.obj

help: ## List targets
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | sed -e 's/:.*## /\t/' | expand -t 12
