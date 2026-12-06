// What's new. The notes are written here with each update that has something to say, under an id; the sheet
// shows by itself once per id, a few seconds after the app comes to the front and only when nothing else is
// presented (the tour, Spotify's own sheets), so it never lands on top of another sheet.
#import <objc/message.h>
#import "Core/SGCore.h"
#import "Settings/SGPageStyle.h"
#import "Settings/SGBackdrop.h"
#import "Shared/Fusion/Fusion.h"
#import "Redesigned/Kit/SGRGlassSettings.h"
#import "WhatsNew.h"

static NSString *const kSeenKey = @"spotifyglass.whatsNew.seen";
static NSString *const kNotesID = @"2026-12-06d";

// symbol, title, what it does and where it is.
static NSArray<NSArray<NSString *> *> *notes(void) {
    return @[
        @[@"arrow.triangle.2.circlepath", @"8D audio", @"The music turns round your head, for headphones. Mod Settings → Audio effects → 8D audio."],
        @[@"flashlight.on.fill", @"Flashlight Sync", @"The torch flashes on the music's kicks and snares, with its own sensitivity and brightness. Mod Settings → Extras."],
        @[@"square.and.pencil", @"Edit info for any track", @"Names, a cover and an animated artwork of your own for the playing track, from the player's ⋯ menu."],
        @[@"play.rectangle", @"More from Taurus 2", @"An animated playlist cover, TV / AirPlay and CarPlay options, and NOVA, an AI DJ that runs on the phone. Mod Settings → Extras."],
        @[@"sparkles", @"Extras from Taurus 2", @"Game Mode (Spotify plays along with a game), a colour or a rainbow for the player's title, and particle themes over the app. Mod Settings → Extras."],
        @[@"speedometer", @"Performance profiles", @"Automatic, Smooth or Efficient: how much the animations may cost. Mod Settings → Performance."],
        @[@"timer", @"Lyrics timing per song", @"Lyrics early or late on one song? Set it for that song alone. Player → ⋯ → Lyrics Timing."],
        @[@"slider.horizontal.3", @"Sound that stays with the song", @"Bass, boost, saturation, speed, pitch and reverb are kept for each song; the others play plain. Bass now goes to 30 dB and saturates past 15. Player → ⋯ → Speed, pitch and sound."],
        @[@"rectangle.landscape.rotate", @"Landscape player", @"Turn the phone: a large cover, the time bar and the lyrics side by side."],
        @[@"location", @"Location", @"The account's country follows where you are, checked at each launch. Mod Settings → Location."],
        @[@"person.2.wave.2", @"Web Jam everywhere", @"Start it from the device picker or a chat; the code and the link come up on tap."],
        @[@"gauge.with.dots.needle.67percent", @"Phone & app stats", @"Memory, CPU, storage, temperature and the build you run. Mod Settings → Developer."],
        @[@"lock.rectangle", @"Cleaner lock screen", @"Lyrics only over a moving artwork; a song without one shows its cover."],
    ];
}

static UIColor *accent(void) {
    return (SGFusionAccent ? SGFusionAccent() : nil) ?: SGAccentMark();
}

@interface SGWhatsNewSheet : UIViewController
@end

@implementation SGWhatsNewSheet {
    UIScrollView *_scroll;
    UIView *_content;
    UIButton *_done;
}

- (UIView *)cardFor:(NSArray<NSString *> *)note {
    UIVisualEffect *effect = SGRedesignedUI() ? SGRGlassEffectNow() : SGGlassEffect();
    UIVisualEffectView *card = [[UIVisualEffectView alloc] initWithEffect:effect ?: [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark]];
    card.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    card.layer.cornerRadius = 22;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    card.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageView *glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:note[0]
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold]]
        ?: [UIImage systemImageNamed:@"sparkles"]];
    glyph.tintColor = UIColor.whiteColor;
    glyph.contentMode = UIViewContentModeCenter;
    glyph.backgroundColor = [accent() colorWithAlphaComponent:0.85];
    glyph.layer.cornerRadius = 12;
    glyph.layer.cornerCurve = kCACornerCurveContinuous;
    glyph.clipsToBounds = YES;
    glyph.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *title = [UILabel new];
    title.text = note[1];
    title.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    title.textColor = UIColor.whiteColor;
    title.numberOfLines = 0;
    UILabel *detail = [UILabel new];
    detail.text = note[2];
    detail.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
    detail.textColor = [UIColor colorWithWhite:1 alpha:0.68];
    detail.numberOfLines = 0;
    UIStackView *text = [[UIStackView alloc] initWithArrangedSubviews:@[title, detail]];
    text.axis = UILayoutConstraintAxisVertical;
    text.spacing = 3;
    text.translatesAutoresizingMaskIntoConstraints = NO;

    [card.contentView addSubview:glyph];
    [card.contentView addSubview:text];
    [NSLayoutConstraint activateConstraints:@[
        [glyph.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor constant:14],
        [glyph.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:14],
        [glyph.widthAnchor constraintEqualToConstant:40],
        [glyph.heightAnchor constraintEqualToConstant:40],
        [text.leadingAnchor constraintEqualToAnchor:glyph.trailingAnchor constant:12],
        [text.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor constant:-14],
        [text.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:13],
        [text.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor constant:-13],
        [card.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:68],
    ]];
    return card;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.view.backgroundColor = SGPageBackground();
    SGBackdropPlace(self.view);

    _scroll = [UIScrollView new];
    _scroll.translatesAutoresizingMaskIntoConstraints = NO;
    _scroll.alwaysBounceVertical = YES;
    _scroll.showsVerticalScrollIndicator = NO;
    [self.view addSubview:_scroll];

    UILabel *heading = [UILabel new];
    heading.text = @"What's new";
    heading.font = [UIFont systemFontOfSize:32 weight:UIFontWeightBold];
    heading.textColor = UIColor.whiteColor;
    UILabel *build = [UILabel new];
    build.text = [NSString stringWithFormat:@"SPMod · build %s", SG_BUILD];
    build.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightMedium];
    build.textColor = [UIColor colorWithWhite:1 alpha:0.55];

    NSMutableArray<UIView *> *rows = [NSMutableArray arrayWithObjects:heading, build, nil];
    for (NSArray<NSString *> *note in notes()) [rows addObject:[self cardFor:note]];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:rows];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    [stack setCustomSpacing:2 afterView:heading];
    [stack setCustomSpacing:18 afterView:build];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    _content = stack;
    [_scroll addSubview:stack];

    UIButtonConfiguration *look = nil;
    SEL glass = NSSelectorFromString(@"prominentGlassButtonConfiguration");
    if ([UIButtonConfiguration respondsToSelector:glass]) look = ((id (*)(id, SEL))objc_msgSend)(UIButtonConfiguration.class, glass);
    if (!look) look = [UIButtonConfiguration filledButtonConfiguration];
    look.title = @"Continue";
    look.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    look.baseBackgroundColor = accent();
    look.baseForegroundColor = UIColor.whiteColor;
    look.buttonSize = UIButtonConfigurationSizeLarge;
    __weak SGWhatsNewSheet *weakSelf = self;
    _done = [UIButton buttonWithConfiguration:look primaryAction:[UIAction actionWithHandler:^(UIAction *action) {
        [weakSelf dismissViewControllerAnimated:YES completion:nil];
    }]];
    _done.tintColor = accent();
    _done.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_done];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_scroll.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scroll.bottomAnchor constraintEqualToAnchor:_done.topAnchor constant:-12],
        [stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:34],
        [stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-12],
        [stack.leadingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.trailingAnchor constant:-20],
        [_done.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],
        [_done.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20],
        [_done.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-12],
        [_done.heightAnchor constraintGreaterThanOrEqualToConstant:52],
    ]];
}
@end

void SGWhatsNewShow(void) {
    UIViewController *top = SGTopController();
    if (!top) return;
    SGWhatsNewSheet *sheet = [SGWhatsNewSheet new];
    sheet.modalPresentationStyle = UIModalPresentationPageSheet;
    UISheetPresentationController *presentation = sheet.sheetPresentationController;
    presentation.detents = @[UISheetPresentationControllerDetent.largeDetent];
    presentation.prefersGrabberVisible = YES;
    presentation.preferredCornerRadius = 34;
    [top presentViewController:sheet animated:YES completion:nil];
    [NSUserDefaults.standardUserDefaults setObject:kNotesID forKey:kSeenKey];
    SGLog(@"what's new: shown for notes %@ (build %s)", kNotesID, SG_BUILD);
}

// Once per notes id. Tried a few times: while another sheet is up, it waits.
static void showIfDue(int tries) {
    if ([[NSUserDefaults.standardUserDefaults stringForKey:kSeenKey] isEqualToString:kNotesID]) return;
    if (tries > 6 || SGAppInBackground()) return;
    UIViewController *top = SGTopController();
    BOOL busy = !top || top.presentingViewController || top.presentedViewController || top.isBeingPresented || top.isBeingDismissed;
    if (busy) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ showIfDue(tries + 1); });
        return;
    }
    SGWhatsNewShow();
}

__attribute__((constructor)) static void watchLaunch(void) {
    __block id watcher = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
                                                                          queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        [NSNotificationCenter.defaultCenter removeObserver:watcher];
        watcher = nil;
        SGLog(@"build %s", SG_BUILD);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ showIfDue(0); });
    }];
}
