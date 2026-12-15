SHELL := /bin/bash
.DELETE_ON_ERROR:
SWIFTC ?= swiftc
BUILD := .build
APP := $(BUILD)/ClipRinse.app
CORE := $(wildcard Sources/Core/*.swift)
UI := $(wildcard Sources/App/*.swift)
PLATFORM := $(shell uname -s)
ifeq ($(PLATFORM),Darwin)
CLT_SDK := $(shell xcode-select -p)/SDKs/MacOSX.sdk
SDKROOT ?= $(if $(wildcard $(CLT_SDK)),$(CLT_SDK),$(shell xcrun --sdk macosx --show-sdk-path))
TARGET ?= $(shell uname -m)-apple-macosx13.0
FLAGS := -sdk "$(SDKROOT)" -target $(TARGET)
endif

.PHONY: all app run test test-core cli clean package icon snapshot
all: app
app: $(APP)/Contents/MacOS/ClipRinse
$(BUILD):
	mkdir -p "$@"

$(APP)/Contents/MacOS/ClipRinse: $(CORE) $(UI) Resources/Info.plist Resources/ClipRinse.icns Makefile | $(BUILD)
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	$(SWIFTC) $(FLAGS) -O -whole-module-optimization $(CORE) $(UI) -o "$@"
	cp Resources/Info.plist "$(APP)/Contents/"
	cp Resources/ClipRinse.icns "$(APP)/Contents/Resources/"
	codesign --force --sign - --identifier org.cliprinse.ClipRinse "$(APP)"

run: app
	open "$(APP)"

cli: $(BUILD)/cliprinse
$(BUILD)/cliprinse: $(CORE) Sources/CLI/main.swift Makefile | $(BUILD)
	$(SWIFTC) $(FLAGS) -O $(CORE) Sources/CLI/main.swift -o "$@"

test-core: $(BUILD)/test-core
	"$<"
$(BUILD)/test-core: $(CORE) Tests/Core/main.swift Tests/cases.json Makefile | $(BUILD)
	$(SWIFTC) $(FLAGS) $(CORE) Tests/Core/main.swift -o "$@"

ifeq ($(PLATFORM),Darwin)
test: test-core $(BUILD)/test-pasteboard
	"$(BUILD)/test-pasteboard"
$(BUILD)/test-pasteboard: $(CORE) Sources/App/Clipboard.swift Tests/Pasteboard/main.swift Makefile | $(BUILD)
	$(SWIFTC) $(FLAGS) $(CORE) Sources/App/Clipboard.swift Tests/Pasteboard/main.swift -o "$@"
else
test: test-core
endif

icon: | $(BUILD)
	$(SWIFTC) $(FLAGS) Scripts/Icon.swift -o $(BUILD)/icon
	$(BUILD)/icon
	iconutil -c icns $(BUILD)/ClipRinse.iconset -o Resources/ClipRinse.icns

package: app cli
	codesign --verify --strict "$(APP)"
	ditto -c -k --keepParent "$(APP)" "$(BUILD)/ClipRinse-macOS-$(shell uname -m).zip"

clean:
	rm -rf "$(BUILD)"

PREVIEW := $(filter-out Sources/App/main.swift,$(UI))
snapshot: $(BUILD)/preview
	"$<"
$(BUILD)/preview: $(CORE) $(PREVIEW) Tests/Preview/main.swift Makefile | $(BUILD)
	$(SWIFTC) $(FLAGS) -whole-module-optimization $(CORE) $(PREVIEW) Tests/Preview/main.swift -o "$@"

UNIVERSAL_APP := $(BUILD)/universal/ClipRinse.app
.PHONY: universal
universal: $(BUILD)/ClipRinse-macOS-universal.zip
$(BUILD)/ClipRinse-%: $(CORE) $(UI) Makefile | $(BUILD)
	$(SWIFTC) -sdk "$(SDKROOT)" -target $*-apple-macosx13.0 -O -whole-module-optimization $(CORE) $(UI) -o "$@"

$(BUILD)/ClipRinse-macOS-universal.zip: $(BUILD)/ClipRinse-arm64 $(BUILD)/ClipRinse-x86_64 Resources/Info.plist Resources/ClipRinse.icns
	mkdir -p "$(UNIVERSAL_APP)/Contents/MacOS" "$(UNIVERSAL_APP)/Contents/Resources"
	lipo -create $(BUILD)/ClipRinse-arm64 $(BUILD)/ClipRinse-x86_64 -output "$(UNIVERSAL_APP)/Contents/MacOS/ClipRinse"
	cp Resources/Info.plist "$(UNIVERSAL_APP)/Contents/"
	cp Resources/ClipRinse.icns "$(UNIVERSAL_APP)/Contents/Resources/"
	codesign --force --sign - --identifier org.cliprinse.ClipRinse "$(UNIVERSAL_APP)"
	codesign --verify --strict --all-architectures "$(UNIVERSAL_APP)"
	ditto -c -k --norsrc --keepParent "$(UNIVERSAL_APP)" "$@"
