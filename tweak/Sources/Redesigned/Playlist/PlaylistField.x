#import "Core/SGCore.h"
#import "Redesigned/Kit/SGRKit.h"
#import "Playlist.h"

NSString *const SGRPlaylistListIdentifier = @"SPTFreeTierPlaylistTableView";

// Above for the bounce at the top of the list, below for the one at the end of it.
static const UIEdgeInsets kBleed = {600, 0, 600, 0};

static char kFieldKey;

#pragma mark - the page's field

static SGRArtworkField *fieldOn(UIView *view) {
    for (UIView *v = view; v; v = v.superview) {
        SGRArtworkField *field = objc_getAssociatedObject(v, &kFieldKey);
        if (field) return field;
    }
    return nil;
}

UIColor *SGRPlaylistFieldColor(UIView *view) {
    SGRArtworkField *field = fieldOn(view);
    return field.fieldColor ?: SGRNeutralField();
}

void SGRPlaylistSetArtwork(UIView *view, UIImage *image) {
    if (image) [fieldOn(view) setArtwork:image identity:nil animated:YES];
}

static SGRArtworkField *fieldIn(UIView *page) {
    SGRArtworkField *field = objc_getAssociatedObject(page, &kFieldKey);
    if (field) return field;
    field = [[SGRArtworkField alloc] initWithFrame:page.bounds];
    field.bleed = kBleed;
    objc_setAssociatedObject(page, &kFieldKey, field, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakPage = page;
    [field whenColored:^{ SGRRevealMark(weakPage, SGRRevealColor); }];
    SGLog(@"redesign playlist: field on the page %.0fx%.0f", page.bounds.size.width, page.bounds.size.height);
    return field;
}

#pragma mark - a second picture of the page

// A playlist has been seen drawn twice, a still and dimmer copy of the page as it was a moment before lying
// over the live one (device, 2026-12-06), from nothing the redesign draws. So the window is looked through for
// what could be showing it: a layer of most of the screen that holds a picture, a backdrop or a portal, and
// a second playlist page or list. Said in the log, a few times a launch, for the next report to name it.
static void noteCopies(CALayer *layer, CGFloat most, NSMutableArray<NSString *> *found, int depth) {
    if (depth > 40 || found.count >= 8) return;
    for (CALayer *sub in layer.sublayers) {
        CGSize size = sub.bounds.size;
        if (size.width * size.height < most) continue;
        NSString *kind = NSStringFromClass(sub.class);
        BOOL copies = [kind containsString:@"Backdrop"] || [kind containsString:@"Portal"];
        if (sub.contents || copies) {
            id owner = sub.delegate;
            NSString *held = [NSString stringWithFormat:@"%@ of %@ in %@, %.0fx%.0f, opacity %.2f%@%@", kind,
                              owner ? NSStringFromClass([owner class]) : @"no view",
                              [sub.superlayer.delegate isKindOfClass:UIView.class] ? NSStringFromClass([sub.superlayer.delegate class]) : @"a layer",
                              size.width, size.height, sub.opacity, sub.hidden ? @", hidden" : @"", sub.contents ? @", a picture" : @""];
            [found addObject:held];
        }
        noteCopies(sub, most, found, depth + 1);
    }
}

static void lookForCopies(UIView *page) {
    static int looks;
    UIWindow *window = page.window;
    if (!window || looks >= 10) return;
    looks++;
    __block int pages = 0, lists = 0;
    SGForEachView(window, ^(UIView *v) {
        NSString *name = NSStringFromClass(v.class);
        if ([name hasSuffix:@"FTPTouchCancellingCollectionView"]) lists++;
        else if ([v.nextResponder isKindOfClass:UIViewController.class] && [NSStringFromClass(v.nextResponder.class) hasSuffix:@"FTPViewController"]) pages++;
    });
    NSMutableArray<NSString *> *found = [NSMutableArray array];
    CGFloat most = window.bounds.size.width * window.bounds.size.height * 0.5;
    NSArray<UIWindow *> *windows = window.windowScene.windows ?: @[window];
    for (UIWindow *each in windows) {
        if (!each.hidden) noteCopies(each.layer, most, found, 0);
    }
    SGLog(@"redesign playlist: %d page(s) and %d list(s) in the window, %lu window(s); layers of half the screen that hold a picture: %@", pages, lists,
          (unsigned long)windows.count, found.count ? [found componentsJoinedByString:@" | "] : @"none");
}

static void lookForCopiesSoon(UIView *page) {
    __weak UIView *weakPage = page;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *shown = weakPage;
        if (shown.window && UIApplication.sharedApplication.applicationState == UIApplicationStateActive) lookForCopies(shown);
    });
}

%hook _TtC35ListUXPlatform_FreeTierPlaylistImpl17FTPViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UIView *page = ((UIViewController *)self).viewIfLoaded;
    if (page) lookForCopiesSoon(page);
}

- (void)viewDidLayoutSubviews {
    SGDebugOnce(@"hook Redesigned/Playlist/PlaylistField.x: -[FTPViewController viewDidLayoutSubviews] first call");
    %orig;
    UIView *page = ((UIViewController *)self).viewIfLoaded;
    if (!page || page.bounds.size.height < 200) return;
    sgr_playlistRoot = page;
    SGRRevealHold(page, SGRRevealPage);
    SGRArtworkField *field = fieldIn(page);
    if (field.superview != page) [page insertSubview:field atIndex:0];
    else if (page.subviews.firstObject != field) {
        SGLoopNote("playlist field sent back");
        [page sendSubviewToBack:field];
    }
    if (!CGRectEqualToRect(field.frame, page.bounds)) field.frame = page.bounds;
}

- (void)viewWillAppear:(BOOL)animated {
    SGDebugOnce(@"hook Redesigned/Playlist/PlaylistField.x: -[FTPViewController viewWillAppear:] first call");
    %orig;
    UIView *page = ((UIViewController *)self).viewIfLoaded;
    if (page) sgr_playlistRoot = page;
}
%end

%hook _TtC35ListUXPlatform_FreeTierPlaylistImpl32FTPTouchCancellingCollectionView
- (void)layoutSubviews {
    SGDebugOnce(@"hook Redesigned/Playlist/PlaylistField.x: -[FTPTouchCancellingCollectionView layoutSubviews] first call");
    %orig;
    UIScrollView *list = (UIScrollView *)self;
    if (list.backgroundColor && SGIsBaseSurface(list.backgroundColor.CGColor)) list.backgroundColor = UIColor.clearColor;
}
%end

%ctor {
    SGDebug(@"module Redesigned/Playlist/PlaylistField.x on");
    // Registered whatever the switch says: the flag rows elsewhere lock to these while it is on.
    SGRedesignForceFlags(@"playlist", @{
        // The page the trees were recorded with (trees/clean/playlist/02.txt).
        @"ios-feature-freetierplaylist.use_collection_view": @YES,
        @"ios-feature-freetierplaylist.context_menu_in_navigation_bar_enabled": @NO,
        // A row is a cover, a title and an artist. The video badge is none of them.
        @"ios-feature-freetierplaylist.hide_video_badge_for_tracks": @YES,
        @"ios-feature-freetierplaylist.pin_curation_actions": @NO,
    });
    if (!SGRedesignedUI()) return;
    %init;
    // Coming back to the app is when the copy has shown.
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil
                                                usingBlock:^(NSNotification *note) {
        UIView *page = sgr_playlistRoot;
        if (page.window) lookForCopiesSoon(page);
    }];
    SGRequireClasses(@[
        @"_TtC35ListUXPlatform_FreeTierPlaylistImpl17FTPViewController",
        @"_TtC35ListUXPlatform_FreeTierPlaylistImpl32FTPTouchCancellingCollectionView",
    ]);
}
