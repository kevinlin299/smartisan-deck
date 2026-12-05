BUNDLE_NAME = SmartisanDeckPrefs
SmartisanDeckPrefs_INSTALL_PATH = /Library/PreferenceBundles
SmartisanDeckPrefs_FILES = SmartisanDeckPrefs.m
SmartisanDeckPrefs_RESOURCE_DIRS = Resources
SmartisanDeckPrefs_FRAMEWORKS = UIKit
# Preferences.framework exists only on device, not in the Xcode SDK, so it
# cannot be linked here. PSListController is resolved at runtime instead.
SmartisanDeckPrefs_LIBRARIES = objc
SmartisanDeckPrefs_CFLAGS = -fobjc-arc

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/bundle.mk
