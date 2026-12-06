#import <UIKit/UIKit.h>

// The playing song's own lyrics timing (Shared/Lyrics/Lyrics.h), as a panel for the player's menu: a slider
// from 2 s earlier to 2 s later in steps of 0.05 s, and its value, which a tap puts back in sync.
extern const CGFloat SGRLyricsTimingPanelHeight;
UIView *SGRLyricsTimingPanelMake(void);
// "In sync", "0.25 s later", "0.10 s earlier".
NSString *SGRLyricsTimingText(NSInteger ms);
