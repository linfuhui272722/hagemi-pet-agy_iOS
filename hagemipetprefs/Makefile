THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:15.6:14.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = HagemiPetPrefs

HagemiPetPrefs_FILES = HPRootListController.m
HagemiPetPrefs_FRAMEWORKS = UIKit Foundation
HagemiPetPrefs_PRIVATE_FRAMEWORKS = Preferences
HagemiPetPrefs_INSTALL_PATH = /Library/PreferenceBundles
HagemiPetPrefs_CFLAGS = -fobjc-arc -Wno-nullability-completeness -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/bundle.mk
