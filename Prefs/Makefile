BUNDLE_NAME = SmartisanDeckPrefs
SmartisanDeckPrefs_INSTALL_PATH = /Library/PreferenceBundles
SmartisanDeckPrefs_FILES = SmartisanDeckPrefs.m
SmartisanDeckPrefs_RESOURCE_DIRS = Resources
SmartisanDeckPrefs_FRAMEWORKS = UIKit Foundation
SmartisanDeckPrefs_CFLAGS = -fobjc-arc
# Preferences.framework only exists on device. Leaving the symbols undefined
# lets them resolve at load time inside the settings process, which is what
# makes subclassing PSListController possible without the SDK.
SmartisanDeckPrefs_LDFLAGS = -Wl,-undefined,dynamic_lookup

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/bundle.mk
