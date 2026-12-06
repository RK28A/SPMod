#import "Core/SGCore.h"
#import "Core/SGCover.h"
#import "PlayerEvents.h"

NSString *const SGPlayerTransitionNotification = @"spotifyglass.playerTransition";
NSString *const SGPlayerTransitionEndedNotification = @"spotifyglass.playerTransitionEnded";
static CFTimeInterval sg_transitionEnds;
static NSUInteger sg_transitionGeneration;

CFTimeInterval SGPlayerTransitionEnds(void) {
    return sg_transitionEnds > CACurrentMediaTime() ? sg_transitionEnds : 0;
}

static void announceTransition(UIViewController *unit, BOOL animated, NSString *what) {
    id<UIViewControllerTransitionCoordinator> coordinator = unit.transitionCoordinator;
    if (!animated || !coordinator) return;
    NSTimeInterval duration = MAX(0.1, coordinator.transitionDuration);
    NSUInteger generation = ++sg_transitionGeneration;
    sg_transitionEnds = CACurrentMediaTime() + duration;
    [NSNotificationCenter.defaultCenter postNotificationName:SGPlayerTransitionNotification object:nil];
    [coordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
        if (generation != sg_transitionGeneration) return;
        sg_transitionEnds = 0;
        [NSNotificationCenter.defaultCenter postNotificationName:SGPlayerTransitionEndedNotification object:nil];
    }];
    static dispatch_once_t once;
    dispatch_once(&once, ^{ SGLog(@"player %@ over %.2fs, by its appearance callbacks", what, duration); });
}

// The player's own top view: the highest of its parents that is still the player's (their classes are all
// NowPlaying's), so what the player itself draws is under it and the app's pages are not.
static UIView *playerRoot(UIViewController *unit) {
    UIViewController *root = unit;
    while (root.parentViewController && [NSStringFromClass(root.parentViewController.class) hasPrefix:@"NowPlaying"]
           && ![NSStringFromClass(root.parentViewController.class) containsString:@"Bar"]) root = root.parentViewController;
    return root.viewIfLoaded;
}

%hook _TtC21NowPlaying_ScrollImpl27NPVBackgroundViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    // Open and still: the pages under it are out of sight until it starts to close.
    UIView *root = playerRoot((UIViewController *)self);
    CGSize size = root.bounds.size, screen = root.window.bounds.size;
    if (root.window && size.width >= screen.width - 1 && size.height >= screen.height - 1) SGSetPageCover(root);
}
- (void)viewWillAppear:(BOOL)animated {
    SGDebugOnce(@"hook Shared/Player/PlayerEvents.x: -[NPVBackgroundViewController viewWillAppear:] first call");
    %orig;
    announceTransition((UIViewController *)self, animated, @"opens");
}
- (void)viewWillDisappear:(BOOL)animated {
    SGDebugOnce(@"hook Shared/Player/PlayerEvents.x: -[NPVBackgroundViewController viewWillDisappear:] first call");
    %orig;
    SGSetPageCover(nil);
    announceTransition((UIViewController *)self, animated, @"closes");
}
%end

%ctor {
    SGDebug(@"module Shared/Player/PlayerEvents.x on");
    %init;
    SGRequireClasses(@[@"_TtC21NowPlaying_ScrollImpl27NPVBackgroundViewController"]);
}
