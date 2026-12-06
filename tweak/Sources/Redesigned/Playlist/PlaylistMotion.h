#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#define SGKeyPlaylistAnimatedCover @"spotifyglass.redesign.playlist.animatedCover"
extern NSNotificationName const SGPlaylistMotionDidChangeNotification;
BOOL SGPlaylistMotionEnabled(void);
UIViewController *SGPlaylistMotionSettingsPage(void);
