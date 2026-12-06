#import "Core/SGCore.h"
#import "Redesigned/Kit/SGRKit.h"
#import "Playlist.h"
#import "PlaylistMotion.h"
#import "Shared/AnimatedArtwork/AnimatedArtwork.h"
#import "Shared/Player/PlayerState.h"
#import <AVFoundation/AVFoundation.h>
#import <objc/message.h>

static const CGFloat kDissolve = 0.46, kTopScrim = 140, kTopScrimAlpha = 0.28;
static const CGFloat kMinHero = 120, kMinCover = 80;

static char kCoverKey, kMetaKey, kPlayKey, kLayoutKey, kToolbarKey, kScrimKey, kBarScrimKey;
static char kIndependentActionsKey;
static char kShuffleKey, kAddKey, kDownloadKey, kInfoKey, kBlockHeightKey, kBlockWatchedKey;
static char kHeroKey, kHeroHeightKey, kRestPlaneKey, kRowKey, kRowWatchedKey, kMoreKey, kCreatorKey, kPinnedMoreKey, kSortKey;
static char kPlateKey;

BOOL SGRPlaylistFullCoverOn(void) {
    static BOOL on;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ on = SGEnabled(SGRKeyPlaylistFullCover); });
    return on;
}

#pragma mark - finding things

@interface SGRWeakView : NSObject
@property (nonatomic, weak) UIView *view;
@end
@implementation SGRWeakView
@end

UIView *SGRPlaylistPageOf(UIView *view) {
    for (UIResponder *r = view; r; r = r.nextResponder) {
        if (![r isKindOfClass:UIViewController.class]) continue;
        if ([NSStringFromClass(r.class) containsString:@"FTPViewController"]) return ((UIViewController *)r).viewIfLoaded;
    }
    return nil;
}

UIViewController *SGRPlaylistHeaderOf(UIView *view) {
    for (UIResponder *r = view; r; r = r.nextResponder) {
        if (![r isKindOfClass:UIViewController.class]) continue;
        return [NSStringFromClass(r.class) containsString:@"FreeTierPlaylist"] ? (UIViewController *)r : nil;
    }
    return nil;
}

static void conceal(UIView *view) {
    if (!view) return;
    if (!view.layer.hidden) view.layer.hidden = YES;
    if (!view.layer.mask) view.layer.mask = [CALayer layer];
    if (view.userInteractionEnabled) view.userInteractionEnabled = NO;
    view.accessibilityElementsHidden = YES;
}

// Spotify's own play button, concealed for good. As playback starts Spotify shows it again and lets it take
// touches, with no layout pass after (the owner's tree of 2026-12-06: header-play-button neither hidden nor
// untouchable once a track played, over the right of the capsule's row). Marked here, it stays as concealed.
static char kKeptKey;

static void concealPlay(UIView *play) {
    if (!play) return;
    objc_setAssociatedObject(play, &kKeptKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    conceal(play);
}

static UIView *firstOfClass(UIView *root, Class wanted) {
    __block UIView *found = nil;
    SGForEachView(root, ^(UIView *v) {
        if (!found && [v isKindOfClass:wanted]) found = v;
    });
    return found;
}

#pragma mark - the cover, full bleed

@interface SGRPlaylistHero : UIView
@property (nonatomic, readonly) UIImageView *picture;
@property (nonatomic) CGFloat coverPixels;   // the widest copy of the artwork it has been shown
- (void)followCover:(UIImageView *)source;
- (void)setMotionFile:(NSURL *)file;
@end

@implementation SGRPlaylistHero {
    CAGradientLayer *_scrim, *_dissolve;   // the dissolve is the layer's mask
    __weak UIImageView *_cover;
    AVPlayerLayer *_motionLayer;
    AVQueuePlayer *_motionPlayer;
    AVPlayerLooper *_motionLooper;
    SGMotionFollower *_motionFollower;
    NSArray *_motionObservers;
}

// Taurus 2's animated cover, held here to the playlist that is playing: the page's own address against the
// player's context, and any page whose address cannot be read. Not on a warm phone, which the clip would warm more.
- (BOOL)motionAllowedFor:(SPTPlayerState *)state {
    if (!SGPlaylistMotionEnabled() || !self.window || SGPerfSpare()) return NO;
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return NO;
    if (UIAccessibilityIsReduceMotionEnabled() || NSProcessInfo.processInfo.isLowPowerModeEnabled) return NO;
    SEL address = NSSelectorFromString(@"spt_pageURI");
    UIResponder *page = SGRPlaylistPageOf(self) ?: self;
    while (page && !([page isKindOfClass:UIViewController.class] && [page respondsToSelector:address])) page = page.nextResponder;
    if (!page) return YES;
    NSString *shown = SGURIString(((id (*)(id, SEL))objc_msgSend)(page, address));
    NSString *playing = SGURIString((state ?: SGPlayerState()).contextURI);
    if (!shown.length) return YES;
    return playing.length && [shown isEqualToString:playing];
}

- (void)motionChanged {
    if (![self motionAllowedFor:nil]) [self setMotionFile:nil];
    [_motionFollower restart];
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO;
    self.accessibilityElementsHidden = YES;
    self.clipsToBounds = YES;

    _picture = [[UIImageView alloc] initWithFrame:self.bounds];
    _picture.contentMode = UIViewContentModeScaleAspectFill;
    _picture.clipsToBounds = YES;
    _picture.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_picture];

    _motionLayer = [AVPlayerLayer layer];
    _motionLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    _motionLayer.hidden = YES;
    [_picture.layer addSublayer:_motionLayer];

    __weak SGRPlaylistHero *weakSelf = self;
    _motionFollower = [[SGMotionFollower alloc] initWithBegin:^BOOL(NSString *uri, SPTPlayerState *state) {
        BOOL allowed = [weakSelf motionAllowedFor:state];
        if (!allowed) [weakSelf setMotionFile:nil];
        return allowed;
    } found:^(NSString *uri, NSURL *file) {
        [weakSelf setMotionFile:file];
    }];
    NSMutableArray *observers = [NSMutableArray array];
    for (NSNotificationName name in @[SGPlaylistMotionDidChangeNotification, UIApplicationDidBecomeActiveNotification,
                                      UIApplicationWillResignActiveNotification, NSProcessInfoPowerStateDidChangeNotification,
                                      NSProcessInfoThermalStateDidChangeNotification,
                                      UIAccessibilityReduceMotionStatusDidChangeNotification]) {
        [observers addObject:[NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                                                                         usingBlock:^(NSNotification *note) { [weakSelf motionChanged]; }]];
    }
    _motionObservers = [observers copy];

    // Above the picture's own layer whatever else is added to the view later.
    _scrim = [CAGradientLayer layer];
    _scrim.zPosition = 1;
    _scrim.colors = @[(id)[UIColor colorWithWhite:0 alpha:kTopScrimAlpha].CGColor, (id)UIColor.clearColor.CGColor];
    [self.layer addSublayer:_scrim];

    _dissolve = [CAGradientLayer layer];
    _dissolve.colors = @[(id)UIColor.blackColor.CGColor, (id)UIColor.blackColor.CGColor,
                         (id)[UIColor colorWithWhite:0 alpha:0.28].CGColor, (id)UIColor.clearColor.CGColor];
    self.layer.mask = _dissolve;
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect bounds = self.bounds;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _motionLayer.frame = bounds;
    _scrim.frame = CGRectMake(0, 0, bounds.size.width, MIN(kTopScrim, bounds.size.height));
    CGFloat height = MAX(1, bounds.size.height), fade = round(height * kDissolve);
    _dissolve.frame = bounds;
    _dissolve.locations = @[@0, @((height - fade) / height), @((height - fade * 0.38) / height), @1];
    [CATransaction commit];
}

- (void)followCover:(UIImageView *)source {
    if (!source) return;
    [self takeCover:source late:NO];
    if (_cover == source) return;
    _cover = source;
    __weak SGRPlaylistHero *weakSelf = self;
    SGRObserveImage(source, ^(UIImageView *view) { [weakSelf takeCover:view late:YES]; });
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) { [self setMotionFile:nil]; return; }
    if (!SGPlaylistMotionEnabled()) return;
    __weak SGRPlaylistHero *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf motionChanged]; });
}

- (void)setMotionFile:(NSURL *)file {
    if (!file || ![self motionAllowedFor:nil]) {
        if (!_motionPlayer) return;
        [_motionPlayer pause];
        _motionLayer.player = nil;
        _motionLayer.hidden = YES;
        _motionLooper = nil;
        _motionPlayer = nil;
        return;
    }
    AVPlayerItem *item = [AVPlayerItem playerItemWithURL:file];
    AVQueuePlayer *player = [AVQueuePlayer queuePlayerWithItems:@[]];
    if (!item || !player) return;
    player.muted = YES;
    player.preventsDisplaySleepDuringVideoPlayback = NO;
    _motionPlayer = player;
    _motionLooper = [AVPlayerLooper playerLooperWithPlayer:player templateItem:item];
    _motionLayer.player = player;
    _motionLayer.hidden = NO;
    [player play];
}

- (void)dealloc {
    for (id observer in _motionObservers) [NSNotificationCenter.defaultCenter removeObserver:observer];
    [_motionPlayer pause];
}

- (void)takeCover:(UIImageView *)source late:(BOOL)late {
    UIImage *image = source.image;
    if (!image || source.bounds.size.width < kMinHero || _picture.image == image) return;

    self.coverPixels = image.size.width;
    _picture.image = image;
    // The page's field takes its colour from the same picture.
    SGRPlaylistSetArtwork(self, image);
    SGRRevealMark(SGRPlaylistPageOf(self), SGRRevealPicture);
    static BOOL logged;
    if (late && !logged) {
        logged = YES;
        SGLog(@"redesign playlist: the cover landed after the header had laid out; the hero took it");
    }
}

@end

static UIImageView *coverImageIn(UIView *cover) {
    __block UIImageView *found = nil, *empty = nil;
    SGForEachView(cover, ^(UIView *v) {
        if (found || ![v isKindOfClass:UIImageView.class]) return;
        UIImageView *image = (UIImageView *)v;
        if (image.bounds.size.width < kMinCover) return;
        if (image.image) found = image;
        else if (!empty) empty = image;
    });
    return found ?: empty;
}

static void applyHero(UIView *layout, UIView *cover, UIView *plane, UIView *block, CGFloat reach, CGFloat stretch) {
    if (!plane || !block) return;
    SGRPlaylistHero *hero = objc_getAssociatedObject(plane, &kHeroKey);
    if (!hero) {
        hero = [[SGRPlaylistHero alloc] initWithFrame:CGRectZero];
        objc_setAssociatedObject(plane, &kHeroKey, hero, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (hero.superview != plane) [plane insertSubview:hero atIndex:0];
    else if (plane.subviews.firstObject != hero) [plane sendSubviewToBack:hero];

    // Grow-only: a header still loading puts the block higher than it ends up.
    CGFloat height = [objc_getAssociatedObject(hero, &kHeroHeightKey) doubleValue];
    CGFloat top = CGRectGetMinY(block.frame);
    if (stretch < 0.5 && top > height + 0.5) {
        height = top;
        objc_setAssociatedObject(hero, &kHeroHeightKey, @(height), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        SGLog(@"redesign playlist: hero %.0fpt across the top of the plane", height);
    }
    if (height < kMinHero) return;
    CGFloat bottom = MAX(kMinHero, round(height + reach)) + stretch;
    // Flexible height as well, for a plane resized after this pass in the same frame.
    hero.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    CGRect frame = CGRectMake(0, 0, plane.bounds.size.width, bottom);
    if (!CGRectEqualToRect(hero.frame, frame)) hero.frame = frame;

    [hero followCover:coverImageIn(cover)];
    conceal(cover);
}

static void applyCard(UIView *cover) {
    if (!cover) return;
    UIImageView *picture = coverImageIn(cover);
    UIView *clipped = picture ?: cover;
    clipped.layer.cornerRadius = SGRRadiusArtwork;
    clipped.layer.cornerCurve = kCACornerCurveContinuous;
    clipped.clipsToBounds = YES;
    SGRShadowPlateIn(cover, &kPlateKey).frame = clipped.frame;
    if (!picture) return;
    if (picture.image && picture.bounds.size.width >= kMinCover) {
        SGRPlaylistSetArtwork(cover, picture.image);
        SGRRevealMark(SGRPlaylistPageOf(cover), SGRRevealPicture);
    }
    SGRObserveImage(picture, ^(UIImageView *view) {
        if (!view.image || view.bounds.size.width < kMinCover) return;
        SGRPlaylistSetArtwork(view, view.image);
        SGRRevealMark(SGRPlaylistPageOf(view), SGRRevealPicture);
    });
}

#pragma mark - the block, the redesign's own

static id viewModelOf(UIViewController *headerVC) {
    SEL controllerSel = NSSelectorFromString(@"headerController"), modelSel = NSSelectorFromString(@"defaultHeaderViewModel");
    if (![headerVC respondsToSelector:controllerSel]) return nil;
    id controller = ((id (*)(id, SEL))objc_msgSend)(headerVC, controllerSel);
    if (![controller respondsToSelector:modelSel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(controller, modelSel);
}

static NSString *modelString(id model, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    if (![model respondsToSelector:sel]) return nil;
    id value = ((id (*)(id, SEL))objc_msgSend)(model, sel);
    return [value isKindOfClass:NSString.class] ? value : nil;
}

static BOOL modelFlag(id model, NSString *name, BOOL fallback) {
    SEL sel = NSSelectorFromString(name);
    if (![model respondsToSelector:sel]) return fallback;
    return ((BOOL (*)(id, SEL))objc_msgSend)(model, sel);
}

// A description is HTML: links to other playlists as <a> and entities for quotes and ampersands.
static NSString *plainText(NSString *html) {
    if (!html.length) return nil;
    static NSRegularExpression *tags;
    if (!tags) tags = [NSRegularExpression regularExpressionWithPattern:@"<[^>]+>" options:0 error:NULL];
    NSMutableString *text = [[tags stringByReplacingMatchesInString:html options:0 range:NSMakeRange(0, html.length)
                                                       withTemplate:@""] mutableCopy];
    NSDictionary<NSString *, NSString *> *entities = @{@"&amp;": @"&", @"&quot;": @"\"", @"&#x27;": @"'", @"&#39;": @"'",
                                                       @"&lt;": @"<", @"&gt;": @">", @"&nbsp;": @" "};
    for (NSString *entity in entities) {
        [text replaceOccurrencesOfString:entity withString:entities[entity] options:0 range:NSMakeRange(0, text.length)];
    }
    NSString *trimmed = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return trimmed.length ? trimmed : nil;
}

static NSString *firstText(UIView *root, UIView *skip) {
    __block NSString *found = nil;
    SGForEachView(root, ^(UIView *v) {
        if (found || ![v isKindOfClass:UILabel.class] || (skip && [v isDescendantOfView:skip])) return;
        NSString *text = [((UILabel *)v).text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (text.length > 1) found = text;
    });
    return found;
}

static NSString *creatorIn(UIView *block) {
    __block UIView *facepile = nil;
    SGForEachView(block, ^(UIView *v) {
        if (!facepile && [NSStringFromClass(v.class) containsString:@"FacepileView"]) facepile = v;
    });
    UIView *row = facepile.superview;
    for (NSUInteger level = 0; row && row != block && level < 3; level++, row = row.superview) {
        NSString *name = firstText(row, facepile);
        if (name) return name;
    }
    return nil;
}

// The length line, as Spotify words it in the app's language: "8 saves • 41h 14m", "1 038 songs".
static NSString *lengthIn(UIView *block) {
    return firstText(SGRFindByIdentifier(block, @"Components.Header.UI.Metadata", &kMetaKey), nil);
}

static void showPlaylist(SGRHeaderInfo *info, UIView *block, UIView *root, id model) {
    NSString *title = modelString(model, @"playlistName") ?: firstText(block, nil);
    [info showTitle:title creator:creatorIn(block) length:lengthIn(block)
              about:plainText(modelString(model, @"playlistDescription"))];

    BOOL liked = [modelString(model, @"formatListType") isEqualToString:@"liked-songs"];
    BOOL own = modelFlag(model, @"isOwnedBySelf", YES) || liked;
    UIView *shuffle = SGRFindByIdentifier(block, @"Components.UI.ShuffleButton", &kShuffleKey);
    UIView *play = SGRFindByIdentifier(root, @"header-play-button", &kPlayKey);
    UIView *save = own ? nil : SGRFindByIdentifier(block, @"Components.UI.AddToButton", &kAddKey);
    UIView *download = SGRFindByIdentifier(block, @"DownloadButton.Granular*", &kDownloadKey);
    BOOL independent = [objc_getAssociatedObject(info, &kIndependentActionsKey) boolValue];
    if (!independent && save && download) {
        independent = YES;
        objc_setAssociatedObject(info, &kIndependentActionsKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (independent) {
        [info showAlbumShuffle:shuffle play:play download:download add:save playColor:SGRPlaylistFieldColor(info)];
    } else {
        [info showShuffle:shuffle play:play trailing:save ?: download
         trailingFallback:[UIImage systemImageNamed:save ? @"plus" : @"arrow.down"] playColor:SGRPlaylistFieldColor(info)];
    }
    // Only what the button draws goes: a concealed layer still sends the actions the capsule fires.
    concealPlay(play);

    [info showCreatorLink:SGRFindByIdentifier(block, @"Components.PlaylistHeader.collaboratorsButton", &kCreatorKey)];

    UIView *page = SGRPlaylistPageOf(root);
    SGRMirrorButton *pinnedMore = SGRPinnedMore(page, &kPinnedMoreKey, SGRFindByIdentifier(block, @"Components.UI.ContextMenuButton*", &kMoreKey));
    pinnedMore.layer.zPosition = 10001;
    __weak UIView *weakPlaylistBlock = block, *weakPlaylistPage = page;
    for (NSNumber *delay in @[@0.3, @1.0]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (weakPlaylistBlock && weakPlaylistPage) {
                SGRMirrorButton *lateMore = SGRPinnedMore(weakPlaylistPage, &kPinnedMoreKey,
                    SGRFindByIdentifier(weakPlaylistBlock, @"Components.UI.ContextMenuButton*", &kMoreKey));
                lateMore.layer.zPosition = 10001;
            }
        });
    }
    SGRPlaylistTakeSort(page, SGRFindByIdentifier(root, @"Components.Header.UI.Toolbar.Button", &kSortKey));
    // The name and Play are what the header waits for; the row's other buttons fade in on their own when late.
    if (title && play) SGRRevealMark(page, SGRRevealHeader);

    static BOOL logged;
    if (!logged && info.window && (title || play)) {
        logged = YES;
        SGLog(@"redesign playlist: own block \"%@\" by %@, \"%@\"; shuffle %@, play %@, %@; model %@",
              title, creatorIn(block) ?: @"nobody", lengthIn(block) ?: @"no length", shuffle ? @"found" : @"missing",
              play ? @"found" : @"missing", save ? @"save" : (download ? @"download" : @"nothing on the right"),
              model ? NSStringFromClass([model class]) : @"missing");
    }
}

static SGRHeaderInfo *applyInfo(UIView *block, UIView *headerRoot, UIViewController *headerVC);

// `view`'s own pass puts the block together again, installed once under `key`.
static void reapplyOnPass(UIView *view, const void *key, UIView *block, UIView *headerRoot, UIViewController *headerVC) {
    if (!view || objc_getAssociatedObject(view, key)) return;
    objc_setAssociatedObject(view, key, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakBlock = block, *weakRoot = headerRoot;
    __weak UIViewController *weakVC = headerVC;
    SGRObserveLayout(view, ^(UIView *laidOut) {
        // A block the view has since left is Spotify's to lay out alone.
        if (!weakBlock || !weakRoot || !weakVC || [objc_getAssociatedObject(weakRoot, &kInfoKey) superview] != weakBlock) return;
        applyInfo(weakBlock, weakRoot, weakVC);
    });
}

static SGRHeaderInfo *applyInfo(UIView *block, UIView *headerRoot, UIViewController *headerVC) {
    SGRHeaderInfo *info = objc_getAssociatedObject(headerRoot, &kInfoKey);
    if (!info) {
        info = [[SGRHeaderInfo alloc] initWithFrame:CGRectZero];
        objc_setAssociatedObject(headerRoot, &kInfoKey, info, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (info.superview != block) {
        if (info.superview) SGLog(@"redesign playlist: the block moved, %@ -> %@", NSStringFromCGRect(info.superview.frame), NSStringFromCGRect(block.frame));
        [block addSubview:info];
    }
    else if (block.subviews.lastObject != info) [block bringSubviewToFront:info];
    for (UIView *sub in block.subviews) {
        if (sub != info) conceal(sub);
    }
    // The page's width, centred on the screen: Spotify's block is 16pt narrower than the page (386 of 402).
    CGFloat x = -[block convertPoint:CGPointZero toView:headerRoot].x;
    CGRect frame = CGRectMake(round(x), 0, headerRoot.bounds.size.width, block.bounds.size.height);
    if (!CGRectEqualToRect(info.frame, frame)) info.frame = frame;
    showPlaylist(info, block, headerRoot, viewModelOf(headerVC));

    reapplyOnPass(block, &kBlockWatchedKey, block, headerRoot, headerVC);
    reapplyOnPass(SGRFindByIdentifier(block, @"HeaderActionsRow", &kRowKey), &kRowWatchedKey, block, headerRoot, headerVC);
    return info;
}

#pragma mark - the header's pass

static void glassUp(UIView *box, const void *key) {
    CGSize size = box.bounds.size;
    if (size.width < 1 || size.height < 1) return;
    if (box.backgroundColor != UIColor.clearColor) box.backgroundColor = UIColor.clearColor;
    if (box.layer.cornerRadius != size.height / 2) box.layer.cornerRadius = size.height / 2;
    SGRGlassCapsuleInside(box, key, size, NO);
}

static void applyToolbar(UIView *headerRoot) {
    static char kFieldKey, kSortBoxKey, kFieldGlassKey, kSortGlassKey;
    UIView *toolbar = SGRFindByIdentifier(headerRoot, @"Components.Header.UI.Toolbar.Content", &kToolbarKey);
    if (!toolbar) return;
    UIView *field = SGRFindByIdentifier(toolbar, @"Components.Header.UI.Toolbar.SearchField", &kFieldKey);
    glassUp(field, &kFieldGlassKey);
    glassUp(SGRFindByIdentifier(toolbar, @"Components.Header.UI.Toolbar.ButtonContainer", &kSortBoxKey), &kSortGlassKey);
    static BOOL logged;
    if (!logged && field.window) {
        logged = YES;
        SGLog(@"redesign playlist: find field %@ in glass, %.0fx%.0f", field.accessibilityLabel,
              field.bounds.size.width, field.bounds.size.height);
    }
}

static void applyScrims(UIView *headerRoot) {
    conceal(SGRFindByIdentifier(headerRoot, @"LiquidGlass.gradientContainer", &kScrimKey));
    if (objc_getAssociatedObject(headerRoot, &kBarScrimKey)) return;
    static Class bar;
    if (!bar) bar = NSClassFromString(@"_TtC28EncoreConsumerMobile_BaseKit19HeaderNavigationBar");
    UIView *navigation = firstOfClass(headerRoot, bar);
    for (UIView *sub in navigation.subviews) {
        if (![NSStringFromClass(sub.class) containsString:@"GradientView"]) continue;
        conceal(sub);
        objc_setAssociatedObject(headerRoot, &kBarScrimKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static UIView *applyBackground(UIView *layout) {
    UIView *container = nil;
    for (UIView *v = layout.superview; v && !container; v = v.superview) {
        for (UIView *sub in v.subviews) {
            if ([sub.accessibilityIdentifier isEqualToString:@"_backgroundViewContainer"]) container = sub;
        }
    }
    UIView *plane = container.subviews.firstObject;
    SGRPlaylistHero *hero = objc_getAssociatedObject(plane, &kHeroKey);
    SGForEachView(container, ^(UIView *v) {
        if (hero && (v == hero || [v isDescendantOfView:hero])) return;
        if ([NSStringFromClass(v.class) containsString:@"GradientView"]) {
            conceal(v);
            return;
        }
        CGColorRef color = v.layer.backgroundColor;
        if (color && SGIsBaseSurface(color)) v.backgroundColor = UIColor.clearColor;
    });
    return plane;
}

static UIView *fullbleedIn(UIView *layout) {
    static Class fullbleed;
    if (!fullbleed) fullbleed = NSClassFromString(@"_TtC28EncoreConsumerMobile_BaseKit26HeaderFullbleedCentralView");
    for (UIView *sub in layout.subviews) {
        if ([sub isKindOfClass:fullbleed]) return sub;
    }
    return nil;
}

static UIView *blockIn(UIView *layout, UIView *cover, UIView *fullbleed) {
    UIView *block = nil;
    CGFloat wide = layout.bounds.size.width * 0.6;
    for (UIView *sub in layout.subviews) {
        if (sub == cover || sub == fullbleed || [sub isKindOfClass:SGRPlaylistHero.class] || sub.bounds.size.width < wide) continue;
        if (!block || CGRectGetMinY(sub.frame) > CGRectGetMinY(block.frame)) block = sub;
    }
    return block;
}

// As the header closes, the cover above it gives way to the theme: what shows behind the bar at the top of a
// scrolled playlist is the theme, the same as behind the tracks. A view of the theme lies over the hero,
// shown by its layer's opacity (the header lays nothing out on it), from none with the header open to all
// of it closed.
static void themeOverHero(UIView *plane, CGFloat height, CGFloat closed) {
    static char kOverKey;
    SGRPlaylistHero *hero = plane ? objc_getAssociatedObject(plane, &kHeroKey) : nil;
    if (!hero.superview || height < 1) return;
    UIView *over = objc_getAssociatedObject(hero, &kOverKey);
    if (!over) {
        over = [UIView new];
        over.userInteractionEnabled = NO;
        over.clipsToBounds = YES;
        over.layer.opacity = 0;
        objc_setAssociatedObject(hero, &kOverKey, over, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (over.superview != hero) {
        [hero addSubview:over];
        SGRAccentWashPlace(over);
    }
    if (!CGRectEqualToRect(over.frame, hero.bounds)) {
        over.frame = hero.bounds;
        SGRAccentWashPlace(over);
    }
    float closing = (float)MIN(1, MAX(0, 1 - (height - closed) / 200));
    if (fabsf(over.layer.opacity - closing) < 0.01) return;
    SGLoopNote("hero theme opacity");
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    over.layer.opacity = closing;
    [CATransaction commit];
}

static void applyHeaderNow(UIView *layout);

// Spotify's header lays out again whenever something in it changes. A pass of the mod's that sets something
// the header answers to would go round with it for ever inside one frame (the black playlist page): past 400
// passes before the run loop turns, the mod's pass stops for that frame and says so.
static void applyHeader(UIView *layout) {
    if (SGLoopGuard("playlist header")) return;
    applyHeaderNow(layout);
}

static void applyHeaderNow(UIView *layout) {
    UIViewController *headerVC = SGRPlaylistHeaderOf(layout);
    UIView *headerRoot = headerVC.viewIfLoaded;
    if (!headerRoot) return;

    UIView *fullbleed = fullbleedIn(layout);
    UIView *cover = SGRFindByIdentifier(layout, @"Components.Header.UI.ArtworkImage", &kCoverKey) ?: fullbleed;
    UIView *block = blockIn(layout, cover, fullbleed);
    if (!block) return;

    UIView *plane = applyBackground(layout);
    applyToolbar(headerRoot);
    applyScrims(headerRoot);
    SGRHeaderInfo *info = applyInfo(block, headerRoot, headerVC);
    // The block rides up into the bar as the header closes, where the title and the buttons showed through the
    // bar's own: it is faded out before it gets there, on its layer, which the header does not lay out on.
    CGFloat closed = layout.window.safeAreaInsets.top + 56;
    float shown = (float)MIN(1, MAX(0, (layout.bounds.size.height - closed - 70) / 90));
    if (layout.bounds.size.height > 1 && fabsf(info.layer.opacity - shown) > 0.01) {
        SGLoopNote("header block opacity");
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        info.layer.opacity = shown;
        [CATransaction commit];
    }
    themeOverHero(plane, layout.bounds.size.height, closed);

    CGFloat planeHeight = plane.bounds.size.height;
    CGFloat restPlane = [objc_getAssociatedObject(plane, &kRestPlaneKey) doubleValue];
    if (planeHeight > 0 && (restPlane <= 0 || planeHeight < restPlane - 0.5)) {
        restPlane = planeHeight;
        objc_setAssociatedObject(plane, &kRestPlaneKey, @(restPlane), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(objc_getAssociatedObject(plane, &kHeroKey), &kHeroHeightKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(block, &kBlockHeightKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat stretch = MAX(0, planeHeight - restPlane);

    CGFloat rest = [objc_getAssociatedObject(block, &kBlockHeightKey) doubleValue];
    if (stretch < 0.5 && block.bounds.size.height > rest) {
        rest = block.bounds.size.height;
        objc_setAssociatedObject(block, &kBlockHeightKey, @(rest), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat reach = rest - SGRHeaderInfoBottom - [info contentHeightForWidth:info.bounds.size.width] + SGRHeaderInfoTitleRise;
    if (cover) {
        if (SGRPlaylistFullCoverOn()) applyHero(layout, cover, plane, block, reach, stretch);
        else applyCard(cover);
    }
}

static UIView *layoutIn(UIView *root) {
    if (!root) return nil;
    SGRWeakView *box = objc_getAssociatedObject(root, &kLayoutKey);
    UIView *layout = box.view;
    if (layout && [layout isDescendantOfView:root]) return layout;
    static Class content;
    if (!content) content = NSClassFromString(@"_TtC28EncoreConsumerMobile_BaseKit19HeaderContentLayout");
    layout = firstOfClass(root, content);
    if (!layout) return nil;
    if (!box) {
        box = [SGRWeakView new];
        objc_setAssociatedObject(root, &kLayoutKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    box.view = layout;
    return layout;
}

%hook _TtC28EncoreConsumerMobile_BaseKit19HeaderContentLayout
- (void)layoutSubviews {
    SGDebugOnce(@"hook Redesigned/Playlist/PlaylistHeader.x: -[HeaderContentLayout layoutSubviews] first call");
    %orig;
    if (SGRPlaylistHeaderOf((UIView *)self)) applyHeader((UIView *)self);
}
%end

%hook _TtC28EncoreConsumerMobile_BaseKit14PlayButtonView
- (void)layoutSubviews {
    SGDebugOnce(@"hook Redesigned/Playlist/PlaylistHeader.x: -[PlayButtonView layoutSubviews] first call");
    %orig;
    UIView *button = (UIView *)self;
    if (button.layer.hidden || ![button.accessibilityIdentifier isEqualToString:@"header-play-button"]) return;
    if (SGRPlaylistHeaderOf(button)) concealPlay(button);
}

- (void)setHidden:(BOOL)hidden {
    %orig(hidden || objc_getAssociatedObject(self, &kKeptKey) != nil);
}

- (void)setUserInteractionEnabled:(BOOL)enabled {
    %orig(enabled && objc_getAssociatedObject(self, &kKeptKey) == nil);
}
%end

%hook SPTFreeTierPlaylistEncoreHeaderViewController
- (void)viewDidLayoutSubviews {
    SGDebugOnce(@"hook Redesigned/Playlist/PlaylistHeader.x: -[SPTFreeTierPlaylistEncoreHeaderViewController viewDidLayoutSubviews] first call");
    %orig;
    UIView *layout = layoutIn(((UIViewController *)self).viewIfLoaded);
    if (layout) applyHeader(layout);
}

- (void)update {
    SGDebugOnce(@"hook Redesigned/Playlist/PlaylistHeader.x: -[SPTFreeTierPlaylistEncoreHeaderViewController update] first call");
    %orig;
    UIView *layout = layoutIn(((UIViewController *)self).viewIfLoaded);
    if (layout) applyHeader(layout);
}

%end

%ctor {
    if (!SGRedesignedUI()) return;
    SGDebug(@"module Redesigned/Playlist/PlaylistHeader.x on");
    %init;
    SGRequireClasses(@[
        @"_TtC28EncoreConsumerMobile_BaseKit19HeaderContentLayout",
        @"SPTFreeTierPlaylistEncoreHeaderViewController",
        @"_TtC28EncoreConsumerMobile_BaseKit14PlayButtonView",
    ]);
}
