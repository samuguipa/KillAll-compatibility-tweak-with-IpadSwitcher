export THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CerrarTodo
CerrarTodo_FILES = Tweak.x
CerrarTodo_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
CerrarTodo_FRAMEWORKS = UIKit

include $(THEOS_MAKE_PATH)/tweak.mk
