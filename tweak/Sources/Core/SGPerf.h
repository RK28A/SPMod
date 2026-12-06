// The performance profile: how much the mod's decorative work (moving artwork, shaders, the visualiser,
// animated backgrounds, the lyrics' sweep) may cost. Read from anywhere, cheaply: the stored choice is kept in
// memory and the phone's heat and Low Power Mode are asked of the system as they are needed.
//
//   Automatic   follows the phone: everything runs, and is spared while the phone is hot or in Low Power Mode
//   Smooth      nothing is spared short of critical heat, and the lyrics may run at the screen's full rate
//   Efficient   always spared: decorative motion rests, backgrounds and lyrics run at their lowest rates
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, SGPerfProfile) {
    SGPerfAutomatic = 0,
    SGPerfSmooth,
    SGPerfEfficient,
};

#define SGKeyPerfProfile @"spotifyglass.performance.profile"
// Posted on the main thread when the profile is changed in settings.
extern NSNotificationName const SGPerfDidChangeNotification;

SGPerfProfile SGPerfProfileNow(void);
void SGPerfSetProfile(SGPerfProfile profile);
// Animated backgrounds and the like at their lowest frame rate.
BOOL SGPerfSpare(void);
// Moving artwork, shaders and the visualiser rest. Low Power Mode is the caller's to add: the redesign has a
// switch of its own for it.
BOOL SGPerfRestMotion(void);
// The most frames a second the lyrics' sweep asks for: 120, 60 or 30.
NSInteger SGPerfLyricsRate(void);
// What is spared now and why, in a few words, for the Performance page.
NSString *SGPerfSummary(void);
