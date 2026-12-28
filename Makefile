# XONIX4 Makefile (macOS and Linux).
# Windows: build with `dub build --compiler=ldc2` directly.

DC      ?= ldc2
DUB     ?= dub
BIN     := xonix4

# raylib-d version pinned in dub.selections.json; the native raylib library
# must match it, so the installer is run at that same version.
RAYLIB_D_VERSION := $(shell sed -n 's/.*"raylib-d": *"\([^"]*\)".*/\1/p' dub.selections.json)

UNAME_S := $(shell uname -s)

# Version from the latest SemVer release tag (vX.Y.Z[-pre]); older tags such as
# v0.4b2 are ignored. Between tags: X.Y.Z-N-gHASH, plus -dirty if modified.
# The codename is the release tag's annotation message.
RELEASE_TAG := $(shell git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*' 2>/dev/null)
GIT_VERSION := $(shell git describe --tags --match 'v[0-9]*.[0-9]*.[0-9]*' --dirty 2>/dev/null | sed 's/^v//')
VERSION     := $(or $(GIT_VERSION),0.0.0-dev+g$(shell git rev-parse --short HEAD 2>/dev/null || echo unknown)$(shell git diff --quiet HEAD 2>/dev/null || echo -dirty))
CODENAME    := $(or $(if $(RELEASE_TAG),$(shell git tag -l --format='%(contents:subject)' $(RELEASE_TAG))),development)

OS   := $(if $(filter Darwin,$(UNAME_S)),macos,$(shell echo $(UNAME_S) | tr A-Z a-z))
ARCH := $(shell uname -m)
DIST := xonix4-$(VERSION)-$(OS)-$(ARCH)

.PHONY: all build run deps toolchain packages raylib version version-files dist release clean help

all: build

build: version-files ## Build the game (default)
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

version: ## Print the version and codename this checkout builds as
	@echo "$(VERSION) ($(CODENAME))"

# Rewrite the generated files only when they change, to avoid needless rebuilds.
version-files:
	@mkdir -p views
	@printf '%s' "$(VERSION)"  | cmp -s - views/VERSION  || printf '%s' "$(VERSION)"  > views/VERSION
	@printf '%s' "$(CODENAME)" | cmp -s - views/CODENAME || printf '%s' "$(CODENAME)" > views/CODENAME

dist: build ## Package binary, raylib, img/ and docs into dist/<name>.tar.gz
	rm -rf dist/$(DIST) dist/$(DIST).tar.gz
	mkdir -p dist/$(DIST)
	cp $(BIN) README.md LICENSE dist/$(DIST)/
	cp -P libraylib* dist/$(DIST)/
	cp -R img dist/$(DIST)/
	tar -C dist -czf dist/$(DIST).tar.gz $(DIST)
	@echo "dist/$(DIST).tar.gz"

release: ## Tag a release on main and push it: make release V=0.4.0 NAME="Codename"
	@echo "$(V)" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$$' \
	  || { echo 'usage: make release V=X.Y.Z[-pre] NAME="Codename"'; exit 1; }
	@test -n "$(NAME)" || { echo 'NAME="Codename" is required'; exit 1; }
	@test "$$(git branch --show-current)" = main || { echo "Releases are tagged on main"; exit 1; }
	@test -z "$$(git status --porcelain)" || { echo "Working tree is not clean"; exit 1; }
	@git fetch -q origin main --tags
	@test "$$(git rev-parse HEAD)" = "$$(git rev-parse origin/main)" || { echo "main is not in sync with origin/main"; exit 1; }
	@! git rev-parse -q --verify "refs/tags/v$(V)" >/dev/null || { echo "Tag v$(V) already exists"; exit 1; }
	git tag -a "v$(V)" -m "$(NAME)"
	git push origin "v$(V)"
	@echo "Pushed v$(V); GitHub Actions will build and publish the release."

clean: ## Remove build outputs (keeps raylib and .dub/)
	-$(DUB) clean
	rm -rf $(BIN) *.o *.obj dist views

help: ## List targets
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | sed -e 's/:.*## /\t/' | expand -t 12
