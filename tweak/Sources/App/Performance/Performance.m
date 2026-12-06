// Mod Settings > Performance. One choice, the profile, read by everything decorative the mod draws
// (Core/SGPerf.h): animated backgrounds, moving artwork, shaders, the visualiser and the lyrics' sweep. The
// page says what is spared now and why, and holds the two switches that go with it. It applies as it is
// chosen, no restart.
#import "Core/SGCore.h"
#import "Core/SGCover.h"
#import "Settings/SGModPage.h"
#import "Settings/SGBackdrop.h"
#import "Redesigned/Kit/SGRTokens.h"
#import "Redesigned/Kit/SGRGlassSheet.h"
#import "App/DevTools/DeviceStats.h"
#import "Performance.h"

static NSArray<NSString *> *profileNames(void) {
    return @[@"Automatic", @"Smooth", @"Efficient"];
}

NSString *SGPerformanceProfileName(void) {
    return profileNames()[SGPerfProfileNow()];
}

static NSString *heatText(void) {
    switch (NSProcessInfo.processInfo.thermalState) {
        case NSProcessInfoThermalStateNominal: return @"Normal";
        case NSProcessInfoThermalStateFair: return @"Warm";
        case NSProcessInfoThermalStateSerious: return @"Hot";
        case NSProcessInfoThermalStateCritical: return @"Critical";
    }
    return @"?";
}

UIViewController *SGPerformancePage(void) {
    SGModRow *profile = SGWithSymbol(SGMenuRow(@"Profile", profileNames(), ^NSString *{ return SGPerformanceProfileName(); },
                                               ^(NSInteger index) { SGPerfSetProfile((SGPerfProfile)index); }), @"speedometer");
    SGModSection *choice = SGNotedSection(nil, @[profile],
        @"Automatic follows the phone: everything runs; backgrounds slow to 15 frames a second once it is warm or in Low Power Mode, and while it is hot the moving artwork rests and the rows' glass is drawn plain.\n"
        @"Smooth spares nothing short of critical heat, and backgrounds and lyrics run as fast as the screen. Uses the most battery.\n"
        @"Efficient always spares: moving artwork, shaders and the visualiser rest, backgrounds run at 15 frames a second and lyrics at 30. Coolest and longest on battery.");

    SGModSection *now = SGSection(@"Now", @[
        SGWithSymbol(SGStatRow(@"State", ^NSString *{ return SGPerfSummary(); }), @"waveform.path.ecg"),
        SGWithSymbol(SGStatRow(@"Moving artwork and shaders", ^NSString *{
            return (SGRedesignedUI() ? SGRLowPowerHoldsMotion() : SGPerfRestMotion()) ? @"Resting" : @"Playing";
        }), @"play.rectangle"),
        SGWithSymbol(SGStatRow(@"Animated backgrounds", ^NSString *{
            if (SGPerfSpare()) return @"15 a second";
            if (SGPerfProfileNow() == SGPerfSmooth) return @"As fast as the screen";
            NSInteger rate = SGInt(SGKeyBackdropRate, 0);
            return rate == 0 ? @"30 a second" : rate == 1 ? @"60 a second" : @"As fast as the screen";
        }), @"sparkles.rectangle.stack"),
        SGWithSymbol(SGStatRow(@"Lyrics", ^NSString *{ return [NSString stringWithFormat:@"%ld a second", (long)SGPerfLyricsRate()]; }), @"quote.bubble"),
        SGWithSymbol(SGStatRow(@"Temperature", ^NSString *{ return heatText(); }), @"thermometer.medium"),
        SGWithSymbol(SGStatRow(@"Low Power Mode", ^NSString *{ return NSProcessInfo.processInfo.lowPowerModeEnabled ? @"On" : @"Off"; }), @"bolt.badge.automatic"),
    ]);

    NSMutableArray<SGModRow *> *more = [NSMutableArray array];
    [more addObject:SGWithSymbol(SGChoiceRow(@"Background frame rate", @"With the Automatic profile, while nothing is spared", SGKeyBackdropRate,
                                             @[@"30 a second", @"60 a second", @"As fast as the screen"], 0), @"film")];
    if (SGRedesignedUIStored()) {
        [more addObject:SGWithSymbol(SGOptionRow(@"Animations in Low Power Mode", @"Moving artwork and backgrounds go on in Low Power Mode. Restart to apply",
                                                 SGRKeyMotionLowPower), @"bolt")];
    }
    // The tests of branch opti-glass, each with its switch so one can be told from the other on the phone.
    NSMutableArray<SGModRow *> *tests = [NSMutableArray array];
    SGModRow *covered = SGOptionRow(@"Rest backgrounds under the player", @"Animated backgrounds stand still while the open player hides them", SGKeyRestCovered);
    covered.defaultOn = YES;
    [tests addObject:SGWithSymbol(covered, @"pause.rectangle")];
    if (SGRedesignedUIStored()) {
        SGModRow *together = SGOptionRow(@"Glass rows drawn together", @"A playlist's glass rows rendered by one container instead of one pane each", SGRKeyGlassGrouped);
        together.defaultOn = YES;
        [tests addObject:SGWithSymbol(together, @"square.stack.3d.down.right")];
    }
    [more addObject:SGWithSymbol(SGPageRow(@"Phone & app stats", ^UIViewController *{ return SGDeviceStatsPage(); }), @"gauge.with.dots.needle.67percent")];

    return [[SGModPage alloc] initWithTitle:@"Performance" intro:nil sections:@[choice, now, SGNotedSection(@"Tests", tests, @"Neither changes how anything looks: if one does, switch it off and say which. Both apply at once."), SGSection(@"More", more)] footer:nil];
}
