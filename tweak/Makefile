TARGET := iphone:clang:latest:16.0
ARCHS := arm64
FINALPACKAGE := 1

SG_VERSION := $(or $(shell cat ../version.txt 2>/dev/null),0.0.0)
PACKAGE_VERSION := $(SG_VERSION)
# The commit and day this dylib was built from, shown in Developer > Phone & app stats and in the log.
SG_BUILD := $(or $(shell git -C .. rev-parse --short HEAD 2>/dev/null),dev)@$(shell date -u +%Y-%m-%d)

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := spotifyglass

spotifyglass_FILES := $(shell find Sources -name '*.m' -o -name '*.x' -o -name '*.swift' | sort)
# Web Jam replaces the browser mirror; retain its sources outside the shipped tweak.
spotifyglass_FILES := $(filter-out Sources/Shared/WebPlayer/%,$(spotifyglass_FILES))
spotifyglass_CFLAGS := -fobjc-arc -ISources -DSG_VERSION=\"$(SG_VERSION)\" -DSG_BUILD=\"$(SG_BUILD)\"
spotifyglass_FRAMEWORKS := UIKit WebKit QuartzCore UniformTypeIdentifiers MediaPlayer CoreImage AudioToolbox AVFoundation CoreVideo ImageIO CoreHaptics Accelerate Network CoreML CoreMotion CoreText NaturalLanguage PhotosUI Metal MetalKit CoreBluetooth
spotifyglass_RESOURCE_DIRS := Resources

spotifyglass_LOGOS_DEFAULT_GENERATOR := internal

SG_AUDIO := ../vendor/audio
spotifyglass_OBJ_FILES := $(SG_AUDIO)/build/ios/libsgaudio.a
Sources/Shared/AudioEffects/SGDSPCrossfeed.m_CFLAGS := -isystem $(SG_AUDIO)/libbs2b
Sources/Shared/AudioEffects/SGDSPLiveprog.m_CFLAGS := -isystem $(SG_AUDIO)/wdl/eel2
Sources/Shared/Jam/LocalJam.x_CFLAGS := -Wno-deprecated-declarations

# NOVA (Sources/Shared/NOVA) runs a language model through llama.cpp, which scripts/build-nova.sh builds into
# vendor/nova. With the library there NOVA is compiled in and SG_NOVA says so to the settings; without it the
# tweak builds as before, NOVA left out.
SG_NOVA := ../vendor/nova
ifneq ($(wildcard $(SG_NOVA)/libnova.a),)
spotifyglass_FILES += $(shell find Sources/Shared/NOVA -name '*.mm' | sort)
spotifyglass_CFLAGS += -DSG_NOVA=1 -I$(SG_NOVA)/include
spotifyglass_OBJ_FILES += $(SG_NOVA)/libnova.a
spotifyglass_LDFLAGS += -lc++
# Per file: Theos hands CCFLAGS to the Swift importer too, which refuses a C++ standard.
Sources/Shared/NOVA/NOVAEngine.mm_CFLAGS := -std=c++17 -Wno-error
else
spotifyglass_FILES := $(filter-out Sources/Shared/NOVA/%,$(spotifyglass_FILES))
endif

include $(THEOS_MAKE_PATH)/tweak.mk

spotifyglass.all.tweak.variables: sg-audio
.PHONY: sg-audio
sg-audio:
	@$(MAKE) --no-print-directory -C $(SG_AUDIO) PLATFORM=ios

before-all::
	@python3 ../scripts/generate-webjam.py
	@bash ../scripts/check-layers.sh Sources
