// SPMod's own: the particle theme chosen in 3D themes is put over the app as it comes to the front, in
// place of the fork's hooks on every page appearing. The overlay and its page are Taurus 2's (NOTICE.md).
#import <UIKit/UIKit.h>
#import "SGThemes3DPage.h"

__attribute__((constructor)) static void SGThemes3DLaunch(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil
                                                usingBlock:^(NSNotification *note) {
        if (![NSUserDefaults.standardUserDefaults boolForKey:@"spotifyglass.theme3d.enabled"]) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [SGThemes3DMenu attachOverlayToKeyWindow];
        });
    }];
}
