SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help build test lint plist ci install uninstall clean

help:
	@printf 'Targets:\n'
	@printf '  make build      Build the release executable\n'
	@printf '  make test       Run the Swift test suite\n'
	@printf '  make lint       Check scripts and LaunchAgent plists\n'
	@printf '  make plist      Generate and lint a LaunchAgent plist\n'
	@printf '  make ci         Run build, test, and lint\n'
	@printf '  make install    Install and load the user LaunchAgent\n'
	@printf '  make uninstall  Unload and remove installed files\n'
	@printf '  make clean      Remove Swift build artifacts\n'

build:
	swift build -c release

test:
	swift test

lint:
	bash -n install.sh
	bash -n uninstall.sh
	plutil -lint com.dynamic-wallpaper.plist
	@tmp_plist="$$(mktemp "$${TMPDIR:-/tmp}/dynamic-wallpaper.XXXXXX.plist")"; \
	trap 'rm -f "$$tmp_plist"' EXIT; \
	bash install.sh --generate-plist "$$tmp_plist" >/dev/null; \
	plutil -lint "$$tmp_plist"

plist:
	@if [ -z "$${PLIST:-}" ]; then \
		plist_path="$$(mktemp "$${TMPDIR:-/tmp}/dynamic-wallpaper.XXXXXX.plist")"; \
	else \
		plist_path="$$PLIST"; \
	fi; \
	bash install.sh --generate-plist "$$plist_path"; \
	printf 'Generated plist: %s\n' "$$plist_path"

ci: build test lint

install:
	./install.sh

uninstall:
	./uninstall.sh

clean:
	rm -rf .build
