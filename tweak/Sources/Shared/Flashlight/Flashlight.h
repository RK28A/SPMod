// The phone's flashlight on the beat: a short flash for each tap Vibrations plays (Haptics/MusicHaptics.x),
// as bright as the tap is strong. Off unless switched on, and never while the app is behind another, the
// phone is hot or in Low Power Mode: the light is the warmest thing a phone has.
#import <Foundation/Foundation.h>

#define SGKeyFlashlightBeat @"spotifyglass.flashlight.beat"

// A tap of `intensity` 0 ... 1 was just played. Main thread.
void SGFlashlightBeat(float intensity);
