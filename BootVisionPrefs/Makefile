ARCHS = arm64e
TARGET := iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = roothide
include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = BootVisionPrefs
BootVisionPrefs_FILES = BVRootListController.m
BootVisionPrefs_FRAMEWORKS = UIKit Foundation PhotosUI
# Preferences is a private iOS framework supplied by the target jailbreak.
# Its headers are used at compile time, while the class is resolved by the
# Settings process at runtime. Do not ask the macOS SDK linker to locate it.
BootVisionPrefs_LDFLAGS = -undefined dynamic_lookup
BootVisionPrefs_INSTALL_PATH = /Library/PreferenceBundles
BootVisionPrefs_CFLAGS = -fobjc-arc -I../Sources/Core -I../Sources/Safety -Wno-deprecated-declarations
BootVisionPrefs_RESOURCE_DIRS = Resources

include $(THEOS_MAKE_PATH)/bundle.mk
