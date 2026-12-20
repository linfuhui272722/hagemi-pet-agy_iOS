THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:15.6:14.0
INSTALL_TARGET_PROCESSES = SpringBoard
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = HagemiPet

HagemiPet_FILES = Tweak.xm \
	Sources/HagemiLog.m \
	Sources/HagemiPrefs.m \
	Sources/HagemiLines.m \
	Sources/HagemiVoicePlayer.m \
	Sources/HagemiRigLoader.m \
	Sources/HagemiFXView.m \
	Sources/HagemiPetView.m \
	Sources/HagemiChatClient.m \
	Sources/HagemiOverlayController.m

HagemiPet_CFLAGS = -fobjc-arc -Wall -Wno-unused-variable -Wno-nullability-completeness -Wno-deprecated-declarations -I$(THEOS_PROJECT_DIR)/Sources
HagemiPet_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore AVFoundation

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += hagemipetprefs
include $(THEOS_MAKE_PATH)/aggregate.mk
