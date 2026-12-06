// A song whose lyrics run early or late is put right for that song alone, from the player's menu. The
// lines move as the thumb does (the lyrics page, the lock screen and the Live Activity all read the
// offset), and what is set is kept under the track's id.
#import "Core/SGCore.h"
#import "Shared/Lyrics/Lyrics.h"
#import "LyricsTiming.h"

const CGFloat SGRLyricsTimingPanelHeight = 92;
static const float kMost = 2000, kStep = 50;

NSString *SGRLyricsTimingText(NSInteger ms) {
    if (!ms) return @"In sync";
    return [NSString stringWithFormat:@"%.2f s %@", labs(ms) / 1000.0, ms > 0 ? @"later" : @"earlier"];
}

@interface SGRLyricsTimingPanel : UIView
@end

@implementation SGRLyricsTimingPanel {
    UILabel *_name;
    UIButton *_value;
    UISlider *_slider;
    NSString *_track;
    NSInteger _shown;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    _track = [SGKaraokePlayingTrack() copy];
    _shown = SGKaraokeSongOffsetMs(_track);
    _name = [UILabel new];
    _name.text = @"This song's lyrics";
    _name.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    _name.textColor = [UIColor colorWithWhite:1 alpha:0.65];
    [self addSubview:_name];
    _value = [UIButton buttonWithType:UIButtonTypeSystem];
    _value.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightSemibold];
    _value.tintColor = UIColor.whiteColor;
    _value.contentHorizontalAlignment = UIControlContentHorizontalAlignmentTrailing;
    _value.accessibilityHint = @"Puts the lyrics back in sync";
    [_value addTarget:self action:@selector(reset) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_value];
    _slider = [UISlider new];
    _slider.minimumValue = -kMost;
    _slider.maximumValue = kMost;
    _slider.value = _shown;
    _slider.minimumTrackTintColor = UIColor.whiteColor;
    _slider.maximumTrackTintColor = [UIColor colorWithWhite:1 alpha:0.25];
    UIImageSymbolConfiguration *small = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
    _slider.minimumValueImage = [[UIImage systemImageNamed:@"backward.end.fill" withConfiguration:small] imageWithTintColor:[UIColor colorWithWhite:1 alpha:0.65] renderingMode:UIImageRenderingModeAlwaysOriginal];
    _slider.maximumValueImage = [[UIImage systemImageNamed:@"forward.end.fill" withConfiguration:small] imageWithTintColor:[UIColor colorWithWhite:1 alpha:0.65] renderingMode:UIImageRenderingModeAlwaysOriginal];
    _slider.accessibilityLabel = @"Lyrics timing for this song";
    _slider.enabled = _track.length > 0;
    [_slider addTarget:self action:@selector(moved) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(ended) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self addSubview:_slider];
    [self show];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width, side = 16;
    _name.frame = CGRectMake(side, 6, width / 2 - side, 24);
    _value.frame = CGRectMake(width / 2, 6, width / 2 - side, 24);
    _slider.frame = CGRectMake(side, 38, width - 2 * side, 36);
}

- (void)show {
    [UIView performWithoutAnimation:^{
        [self->_value setTitle:SGRLyricsTimingText(self->_shown) forState:UIControlStateNormal];
        [self->_value layoutIfNeeded];
    }];
    _value.enabled = _shown != 0;
    _slider.accessibilityValue = SGRLyricsTimingText(_shown);
}

- (void)moved {
    NSInteger ms = (NSInteger)(roundf(_slider.value / kStep) * kStep);
    if (ms == _shown) return;
    // The middle is felt as the thumb crosses it.
    if (!ms || !_shown) [[UISelectionFeedbackGenerator new] selectionChanged];
    _shown = ms;
    SGKaraokeSetSongOffsetMs(_track, ms);
    [self show];
}

- (void)ended {
    _slider.value = _shown;
    SGLog(@"lyrics: %@ timed %+ld ms from the player's menu", _track, (long)_shown);
}

- (void)reset {
    _shown = 0;
    SGKaraokeSetSongOffsetMs(_track, 0);
    [_slider setValue:0 animated:YES];
    [self show];
    SGLog(@"lyrics: %@ back in sync", _track);
}
@end

UIView *SGRLyricsTimingPanelMake(void) {
    return [[SGRLyricsTimingPanel alloc] initWithFrame:CGRectMake(0, 0, 320, SGRLyricsTimingPanelHeight)];
}
