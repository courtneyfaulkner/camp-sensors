PREFIX ?= $(HOME)/.local

# Xcode's toolchain includes Swift Testing. The Command Line Tools do not.
# Use Xcode for this project without changing the system-wide xcode-select setting.
XCODE_DEVELOPER := /Applications/Xcode.app/Contents/Developer
ifeq ($(DEVELOPER_DIR),)
ifneq ($(wildcard $(XCODE_DEVELOPER)),)
export DEVELOPER_DIR := $(XCODE_DEVELOPER)
endif
endif

SWIFT_FLAGS := -Xswiftc -warnings-as-errors

.PHONY: test lint app cli install dmg

test:
	swift test $(SWIFT_FLAGS)

lint:
	swift format lint --strict --recursive Sources Tests

app:
	./scripts/build-app.sh

cli:
	swift build -c release --product camp-sensors $(SWIFT_FLAGS)

install: app cli
	mkdir -p "$(HOME)/Applications" "$(PREFIX)/bin"
	rm -rf "$(HOME)/Applications/Camp Sensors.app"
	cp -R "build/Camp Sensors.app" "$(HOME)/Applications/Camp Sensors.app"
	cp .build/release/camp-sensors "$(PREFIX)/bin/camp-sensors"

dmg:
	./scripts/build-dmg.sh
