PROJECT       := Buddr.xcodeproj
SCHEME        := Buddr
CONFIG        ?= Debug
DERIVED_DATA  := build/DerivedData
APP           := $(DERIVED_DATA)/Build/Products/$(CONFIG)/Buddr.app
SOURCES       := Buddr BuddrTests scripts
ARCH          := $(shell uname -m)
INSTALL_DIR   ?= $(HOME)/Applications
RELEASE_APP   := $(DERIVED_DATA)/Build/Products/Release/Buddr.app
RESULT_BUNDLE := build/Test.xcresult
MEASURE       := build/measure
SCREENSHOTS   := build/screenshots
# With variants compiled in, a binary of its own, built every time (VARIANTS may name another file).
PREVIEWS      := build/previews-renderer$(if $(VARIANTS),-variants)
# The app's sources without its @main entry point, compiled into the screenshots and previews scripts (with the
# image writing they share), on every core.
APP_SOURCES   := $(shell find Buddr -name '*.swift' ! -name BuddrApp.swift)
SCRIPT_SWIFTC := xcrun swiftc -swift-version 6 -parse-as-library -module-name Buddr -target $(ARCH)-apple-macos14.0 \
	-j $(shell sysctl -n hw.ncpu)

# The commit the app is built from, with "-dirty" when the tree has changes (untracked files too: the synchronized
# folders pick them up); the app shows it next to the version (Config/Info.plist, RuntimeEnvironment.commit).
COMMIT        := $(shell git rev-parse --short HEAD 2>/dev/null)$(if $(shell git status --porcelain 2>/dev/null),-dirty)

XCODEBUILD    := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration $(CONFIG) \
	-destination 'platform=macOS,arch=$(ARCH)' -derivedDataPath $(DERIVED_DATA) -quiet BUDDR_COMMIT=$(COMMIT)

.PHONY: build test coverage run install uninstall release publish measure screenshots previews format lint clean

build:
	$(XCODEBUILD) build

test:
	$(XCODEBUILD) test

# Coverage collection is enabled in the scheme (app target only); this keeps the result bundle and prints the report.
coverage:
	rm -rf "$(RESULT_BUNDLE)"
	$(XCODEBUILD) -resultBundlePath "$(RESULT_BUNDLE)" test
	xcrun xccov view --report --only-targets "$(RESULT_BUNDLE)"
	xcrun xccov view --report --files-for-target Buddr.app "$(RESULT_BUNDLE)"

run: build
	pkill -x Buddr || true
	open "$(APP)"

# Release build copied to INSTALL_DIR (default ~/Applications); stops any running Buddr, including a dev build.
install:
	$(MAKE) build CONFIG=Release
	pkill -x Buddr || true
	mkdir -p "$(INSTALL_DIR)"
	rm -rf "$(INSTALL_DIR)/Buddr.app"
	ditto "$(RELEASE_APP)" "$(INSTALL_DIR)/Buddr.app"
	open "$(INSTALL_DIR)/Buddr.app"

uninstall:
	pkill -x Buddr || true
	rm -rf "$(INSTALL_DIR)/Buddr.app"

# Signed and notarized zip of a tagged commit in build/release (scripts/release.sh).
release:
	scripts/release.sh

# The release in build/release as a draft GitHub release of its pushed tag (scripts/publish.sh).
publish:
	scripts/publish.sh

# Measures the running Buddr (scripts/measure.swift --help); options in ARGS, e.g. make measure ARGS="--label idle".
# Compiled once: running the script through `xcrun swift` compiles it every time and keeps ~300 MB for the run.
measure: $(MEASURE)
	$(MEASURE) $(ARGS)

$(MEASURE): scripts/measure.swift
	mkdir -p build
	xcrun swiftc -O -o $@ $<

# The README images in docs/images, rendered from the app's code (scripts/screenshots.swift).
screenshots: $(SCREENSHOTS)
	$(SCREENSHOTS)

$(SCREENSHOTS): scripts/screenshots.swift scripts/ImageFiles.swift $(APP_SOURCES)
	mkdir -p build
	$(SCRIPT_SWIFTC) -o $@ $^

# Every clip of a buddy as GIFs in build/previews/<buddy> (scripts/previews.swift): BUDDY=<BuddyID>, all without it;
# VARIANTS=<file.swift> adds the clips of its PreviewVariants in build/previews/variants.
previews: $(PREVIEWS)
	$(PREVIEWS) $(BUDDY)

$(PREVIEWS): scripts/previews.swift scripts/ImageFiles.swift $(APP_SOURCES) $(if $(VARIANTS),$(VARIANTS) FORCE)
	mkdir -p build
	$(SCRIPT_SWIFTC) $(if $(VARIANTS),-D VARIANTS) -o $@ $(filter %.swift,$^)

FORCE:

format:
	xcrun swift-format format --in-place --recursive --parallel $(SOURCES)

lint:
	xcrun swift-format lint --strict --recursive --parallel $(SOURCES)

clean:
	rm -rf build
