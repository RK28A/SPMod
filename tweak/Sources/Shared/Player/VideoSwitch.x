// Switch to video hidden from the player, under either look (SGKeyHideVideoSwitch, off until switched on).
//
// The switch is the chip Spotify puts over the track's title for a song with a music video, Switch to
// video and, once switched, Switch to audio. Its accessibility identifier is nowplaying-npv-musicvideos-switch:
// in 9.1.78's strings it sits between NowPlaying_ElementsKit's AudioVideoSwitchButtonAdapter and the
// sNowPlayingMusicVideosSwitchToVideo and ...SwitchToAudio strings, and no recorded tree shows it yet. The
// chips are FloatingElementsUnit's (Redesigned/Player/PlayerLyrics.x), a unit of Spotify's player that both
// looks keep, so its pass looks for it there. It goes by alpha, not hidden, since it may sit in one of
// Spotify's stacks (AGENTS.md), and takes no touches and says nothing to VoiceOver.
#import "Core/SGCore.h"
#import "PlayerSettings.h"
#import "Shared/AirPlay/AirPlay.h"
#import <objc/runtime.h>

static NSString *const kSwitchIdentifier = @"nowplaying-npv-musicvideos-switch";

static UIView *switchIn(UIView *root, int depth) {
    if ([root.accessibilityIdentifier isEqualToString:kSwitchIdentifier]) return root;
    if (depth > 10) return nil;
    for (UIView *child in root.subviews) {
        UIView *found = switchIn(child, depth + 1);
        if (found) return found;
    }
    return nil;
}

%hook _TtC20NowPlaying_ModesImpl20FloatingElementsUnit
- (void)viewDidLayoutSubviews {
    SGDebugOnce(@"hook Shared/Player/VideoSwitch.x: -[FloatingElementsUnit viewDidLayoutSubviews] first call");
    %orig;
    UIView *videoSwitch = switchIn(((UIViewController *)self).viewIfLoaded, 0);
    if (!videoSwitch) return;
    // Hidden always by its own switch, or only while the sound goes to AirPlay (TV / AirPlay, from Taurus 2);
    // what it was is kept so it comes back when AirPlay ends.
    static char kWasKey;
    static BOOL always;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ always = SGHidden(SGKeyHideVideoSwitch); });
    NSArray<NSNumber *> *was = objc_getAssociatedObject(videoSwitch, &kWasKey);
    if (!always && !(SGAirPlayOutputActive() && !SGFlag(SGKeyAirPlayShowVideoSwitch, YES))) {
        if (!was) return;
        videoSwitch.alpha = was[0].doubleValue;
        videoSwitch.userInteractionEnabled = was[1].boolValue;
        videoSwitch.accessibilityElementsHidden = was[2].boolValue;
        objc_setAssociatedObject(videoSwitch, &kWasKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!was) objc_setAssociatedObject(videoSwitch, &kWasKey, @[@(videoSwitch.alpha), @(videoSwitch.userInteractionEnabled),
                                                              @(videoSwitch.accessibilityElementsHidden)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    static BOOL logged;
    if (!logged) {
        logged = YES;
        SGLog(@"player: Switch to video hidden, %@ %@", NSStringFromClass(videoSwitch.class), NSStringFromCGRect(videoSwitch.frame));
    }
    videoSwitch.alpha = 0;
    videoSwitch.userInteractionEnabled = NO;
    videoSwitch.accessibilityElementsHidden = YES;
}
%end

%ctor {
    SGDebug(@"module Shared/Player/VideoSwitch.x on");
    if (!SGHidden(SGKeyHideVideoSwitch) && SGFlag(SGKeyAirPlayShowVideoSwitch, YES)) return;
    %init;
    SGRequireClasses(@[@"_TtC20NowPlaying_ModesImpl20FloatingElementsUnit"]);
}
