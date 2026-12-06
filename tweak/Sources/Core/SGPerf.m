#import <stdatomic.h>
#import "SGPerf.h"
#import "SGPrefs.h"
#import "SGLog.h"

NSNotificationName const SGPerfDidChangeNotification = @"SGPerfDidChangeNotification";

static atomic_long sg_profile = -1;

SGPerfProfile SGPerfProfileNow(void) {
    long profile = atomic_load(&sg_profile);
    if (profile < 0) {
        profile = SGInt(SGKeyPerfProfile, SGPerfAutomatic);
        if (profile < SGPerfAutomatic || profile > SGPerfEfficient) profile = SGPerfAutomatic;
        atomic_store(&sg_profile, profile);
    }
    return (SGPerfProfile)profile;
}

void SGPerfSetProfile(SGPerfProfile profile) {
    SGSetInt(SGKeyPerfProfile, profile);
    atomic_store(&sg_profile, (long)profile);
    SGLog(@"performance: profile %ld, %@", (long)profile, SGPerfSummary());
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:SGPerfDidChangeNotification object:nil];
    });
}

// Fair, the first step up from cool: reached within minutes of use, long before iOS dims the screen.
static BOOL warm(void) {
    return NSProcessInfo.processInfo.thermalState >= NSProcessInfoThermalStateFair;
}

static BOOL hot(void) {
    return NSProcessInfo.processInfo.thermalState >= NSProcessInfoThermalStateSerious;
}

static BOOL critical(void) {
    return NSProcessInfo.processInfo.thermalState >= NSProcessInfoThermalStateCritical;
}

BOOL SGPerfSpare(void) {
    switch (SGPerfProfileNow()) {
        case SGPerfSmooth: return critical();
        case SGPerfEfficient: return YES;
        case SGPerfAutomatic: break;
    }
    return warm() || NSProcessInfo.processInfo.lowPowerModeEnabled;
}

BOOL SGPerfPlainGlass(void) {
    switch (SGPerfProfileNow()) {
        case SGPerfSmooth: return critical();
        case SGPerfEfficient: return YES;
        case SGPerfAutomatic: break;
    }
    return hot();
}

BOOL SGPerfRestMotion(void) {
    switch (SGPerfProfileNow()) {
        case SGPerfSmooth: return critical();
        case SGPerfEfficient: return YES;
        case SGPerfAutomatic: break;
    }
    return hot();
}

NSInteger SGPerfLyricsRate(void) {
    switch (SGPerfProfileNow()) {
        case SGPerfSmooth: return critical() ? 30 : 120;
        case SGPerfEfficient: return 30;
        case SGPerfAutomatic: break;
    }
    return hot() ? 30 : 60;
}

NSString *SGPerfSummary(void) {
    BOOL lowPower = NSProcessInfo.processInfo.lowPowerModeEnabled;
    switch (SGPerfProfileNow()) {
        case SGPerfSmooth:
            return critical() ? @"Spared: the phone is critically hot" : @"Nothing spared";
        case SGPerfEfficient:
            return @"Motion resting, lowest frame rates";
        case SGPerfAutomatic:
            break;
    }
    if (hot()) return @"Spared: the phone is hot";
    if (warm()) return @"Backgrounds slowed: the phone is warm";
    if (lowPower) return @"Spared: Low Power Mode";
    return @"Everything running";
}
