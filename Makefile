# BootVision - RootHide (Dopamine) tweak. Build on macOS/Xcode for a loadable arm64e (new ABI) binary.
export THEOS ?= $(HOME)/theos-roothide

ARCHS = arm64e
TARGET := iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = roothide
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = BootVision
BootVision_FILES = Tweak/Tweak.x $(wildcard Sources/*/*.m)
BootVision_CFLAGS = -fobjc-arc -ISources/Core -ISources/Detector -ISources/Log -ISources/UI -ISources/Safety -Wno-deprecated-declarations
BootVision_FRAMEWORKS = UIKit Foundation QuartzCore CoreGraphics ImageIO


SUBPROJECTS += BootVisionPrefs

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
