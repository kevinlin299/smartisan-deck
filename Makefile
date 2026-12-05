TARGET := iphone:clang:latest:15.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SmartisanDeck

SmartisanDeck_FILES = $(shell find Sources/SmartisanDeck -name '*.swift') $(shell find Sources/SmartisanDeck -name '*.m')
SmartisanDeck_FRAMEWORKS = UIKit Foundation
SmartisanDeck_SWIFTFLAGS = -Osize

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard"
