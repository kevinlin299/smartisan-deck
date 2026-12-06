TARGET := iphone:clang:latest:15.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

# 主 tweak：只改 SpringBoard 布局
TWEAK_NAME = SmartisanDeck
# System processes such as SpringBoard can be arm64e on A12+ devices.
# Keep the standalone settings app on the global arm64 default.
SmartisanDeck_ARCHS = arm64 arm64e
SmartisanDeck_FILES = $(shell find Sources/SmartisanDeck -name '*.swift') $(shell find Sources/SmartisanDeck -name '*.m')
SmartisanDeck_FRAMEWORKS = UIKit Foundation
SmartisanDeck_SWIFTFLAGS = -Osize -ISources/SmartisanDeck/include
SmartisanDeck_SWIFT_BRIDGING_HEADER = Sources/SmartisanDeck/include/SmartisanDeck-Bridging-Header.h

include $(THEOS_MAKE_PATH)/tweak.mk

# 设置 App：独立进程，不碰 Preferences 框架
TOOL_NAME = SmartisanDeckSettings
SmartisanDeckSettings_INSTALL_PATH = /Applications/SmartisanDeck.app
SmartisanDeckSettings_FILES = $(shell find Sources/App -name '*.m')
SmartisanDeckSettings_FRAMEWORKS = UIKit Foundation
SmartisanDeckSettings_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tool.mk
