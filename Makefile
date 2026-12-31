.PHONY: build check test test-core test-app test-core-app test-tooling test-all app dmg icon run dev clean
TOOLING_TESTS = HowlerAppTests\.(HomebrewTests|ReleaseSigningTests|ReleaseNotesTests|CaptureLinkBundleTests)

build:
	swift build

test: test-core

test-core:
	./scripts/test-core.sh

test-app:
	swift test --filter HowlerAppTests --skip '$(TOOLING_TESTS)'

test-core-app:
	swift test --filter 'Howler(Core|App)Tests' --skip '$(TOOLING_TESTS)'

test-tooling:
	swift test --filter '$(TOOLING_TESTS)'

test-all:
	swift test

# Unified local verification entry: runs all Swift suites (including release workflow fixtures) and checks every shell script.
check: test-all
	for script in scripts/*.sh; do bash -n "$$script" || exit 1; done

# Assembles build/stage.noindex/<APP_NAME>.app and build/<APP_NAME>.zip (universal binary, ad-hoc signed).
app:
	./scripts/bundle.sh

# Wraps the app into build/<APP_NAME>.dmg (with an Applications link).
dmg: app
	./scripts/dmg.sh

# Re-renders Resources/AppIcon.icns from Sources/Howler/AppIconArt.swift.
icon:
	./scripts/icon.sh

run: app
	. ./app.config && open "build/stage.noindex/$$APP_NAME.app"

dev:
	./scripts/bundle.sh --dev

clean:
	rm -rf .build build
