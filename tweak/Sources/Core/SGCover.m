#import "SGCover.h"

NSNotificationName const SGPageCoverDidChangeNotification = @"SGPageCoverDidChangeNotification";

static __weak UIView *sg_cover;

void SGSetPageCover(UIView *cover) {
    if (sg_cover == cover) return;
    sg_cover = cover;
    [NSNotificationCenter.defaultCenter postNotificationName:SGPageCoverDidChangeNotification object:nil];
}

UIView *SGPageCover(void) {
    return sg_cover;
}
