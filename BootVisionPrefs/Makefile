ARCHS = arm64e
TARGET := iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = roothide
include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = BootVisionPrefs
BootVisionPrefs_FILES = BVRootListController.m
BootVisionPrefs_FRAMEWORKS = UIKit Foundation PhotosUI
BootVisionPrefs_PRIVATE_FRAMEWORKS = Preferences
BootVisionPrefs_INSTALL_PATH = /Library/PreferenceBundles
BootVisionPrefs_CFLAGS = -fobjc-arc -I../Sources/Core -I../Sources/Safety -Wno-deprecated-declarations
BootVisionPrefs_RESOURCE_DIRS = Resources

include $(THEOS_MAKE_PATH)/bundle.mk
