// What covers the app's pages whole: the full player, while it is open and still. A page's decoration that
// nobody can see then (an animated background) rests until the cover goes. Main thread.
#import <UIKit/UIKit.h>

// On unless switched off (Performance, a test): animated backgrounds under the open player stand still.
#define SGKeyRestCovered @"spotifyglass.performance.restCovered"

// Posted when the cover comes or goes.
extern NSNotificationName const SGPageCoverDidChangeNotification;
// `cover` is the view that hides everything under it in its window, nil once it starts to leave.
void SGSetPageCover(UIView *cover);
UIView *SGPageCover(void);
