#import "Core/SGCore.h"
#import "Settings/SGModPage.h"
#import "Settings/SGPageStyle.h"
#import "PlaylistMotion.h"

NSNotificationName const SGPlaylistMotionDidChangeNotification = @"spotifyglass.redesign.playlist.animatedCover.didChange";

BOOL SGPlaylistMotionEnabled(void) {
    return SGFlag(SGKeyPlaylistAnimatedCover, NO);
}

UIViewController *SGPlaylistMotionSettingsPage(void) {
    SGModRow *enabled = SGOptionRow(@"Animated playlist cover",
        @"The playing track's Canvas or animated artwork in the header of the playlist it plays from", SGKeyPlaylistAnimatedCover);
    enabled.changed = ^(BOOL on) {
        [[NSNotificationCenter defaultCenter] postNotificationName:SGPlaylistMotionDidChangeNotification object:nil];
    };
    return [[SGModPage alloc] initWithTitle:@"Animated playlist cover"
        intro:@"While a playlist plays, the large artwork at its top shows the current track's Canvas or animated artwork in place of the still cover."
        sections:@[SGSection(nil, @[enabled])]
        footer:@"It uses the sources chosen in Animated artwork. A track with no clip keeps the playlist's cover, and so does a warm phone, Low Power Mode or Reduce Motion."];
}
