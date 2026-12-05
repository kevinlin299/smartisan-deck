TARGET := iphone:clang:latest:15.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SmartisanDeck

SmartisanDeck_FILES = $(shell find Sources/SmartisanDeck -name '*.swift') $(shell find Sources/SmartisanDeck -name '*.m')
SmartisanDeck_FRAMEWORKS = UIKit Foundation
SmartisanDeck_SWIFTFLAGS = -Osize -ISources/SmartisanDeck/include
SmartisanDeck_SWIFT_BRIDGING_HEADER = Sources/SmartisanDeck/include/SmartisanDeck-Bridging-Header.h

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
