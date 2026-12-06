#import <objc/runtime.h>
#import "Core/SGCore.h"
#import "Core/SGGlass.h"
#import "SGRGlassSheet.h"
#import "SGRGlassSettings.h"
#import "SGRThemedPane.h"
#import "SGREntrance.h"

@interface SGRSheetCard : NSObject
@property (nonatomic, strong) UIView *card;
@property (nonatomic) CGRect frame;      // in the row
@property (nonatomic) CGFloat radius;
@property (nonatomic) NSInteger look;
@end

@implementation SGRSheetCard
@end

@interface SGRGlassSheet : NSObject
@property (nonatomic, strong) UIVisualEffectView *container;
@property (nonatomic, strong) NSMapTable<UIView *, SGRSheetCard *> *cards;   // rows held weakly
@end

@implementation SGRGlassSheet
@end

static char kSheetKey;
// Behind the rows and in front of the theme's pane (SGRThemedPane, -100), as a card in its row is (-50).
static const CGFloat kSheetZ = -50;

BOOL SGRGlassGrouped(void) {
    static Class container;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ container = NSClassFromString(@"UIGlassContainerEffect"); });
    if (!container || !SGFlag(SGRKeyGlassGrouped, YES)) return NO;
    return !SGPerfPlainGlass() && SGRGlassStyleNow() != 3;
}

static SGRGlassSheet *sheetOf(UIScrollView *list, BOOL create) {
    SGRGlassSheet *sheet = objc_getAssociatedObject(list, &kSheetKey);
    if (sheet || !create) return sheet;
    UIVisualEffect *effect = [NSClassFromString(@"UIGlassContainerEffect") new];
    if (![effect isKindOfClass:UIVisualEffect.class]) return nil;
    // Cards a few points apart stay cards: with a spacing the container runs neighbours into one shape.
    @try { [effect setValue:@0 forKey:@"spacing"]; } @catch (NSException *exception) {}
    sheet = [SGRGlassSheet new];
    sheet.container = [[UIVisualEffectView alloc] initWithEffect:effect];
    sheet.container.userInteractionEnabled = NO;
    sheet.container.accessibilityElementsHidden = YES;
    sheet.container.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    sheet.container.layer.zPosition = kSheetZ;
    sheet.cards = [NSMapTable weakToStrongObjectsMapTable];
    objc_setAssociatedObject(list, &kSheetKey, sheet, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    static dispatch_once_t once;
    dispatch_once(&once, ^{ SGLog(@"glass sheet: the rows' cards of %@ are drawn by one container", NSStringFromClass(list.class)); });
    return sheet;
}

static void keepContainer(SGRGlassSheet *sheet, UIScrollView *list) {
    UIView *container = sheet.container;
    if (container.superview != list) {
        SGLoopNote("glass sheet inserted");
        [list insertSubview:container atIndex:0];
    }
    // The list's bounds are its window on its content: the container stays over what is on screen.
    CGRect frame = list.bounds;
    if (CGRectEqualToRect(container.frame, frame)) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    container.frame = frame;
    [CATransaction commit];
}

static void place(SGRGlassSheet *sheet, UIScrollView *list, UIView *row, SGRSheetCard *entry) {
    UIView *card = entry.card, *content = sheet.container.contentView;
    BOOL shown = row.window && row.superview == list && !row.hidden && row.alpha > 0.01;
    CGRect rect = shown ? [content convertRect:entry.frame fromView:row] : CGRectZero;
    // A row passing under the page's pinned bar is masked from its top down to the bar's edge
    // (Playlist/PlaylistRows.x): its card ends at the same edge.
    CAGradientLayer *veil = shown && [row.layer.mask isKindOfClass:CAGradientLayer.class] ? (CAGradientLayer *)row.layer.mask : nil;
    if (veil.locations.count == 4) {
        CGFloat cut = veil.locations[2].doubleValue * row.bounds.size.height - CGRectGetMinY(entry.frame);
        if (cut > 0) {
            rect.origin.y += cut;
            rect.size.height -= cut;
        }
    }
    if (!shown || rect.size.height < 12 || rect.size.width < 1 || !CGRectIntersectsRect(rect, content.bounds)) {
        if (!card.hidden) card.hidden = YES;
        return;
    }
    // The zoom on lists draws a row's contents a little smaller away from the middle (SGRGlassZoomList).
    CGFloat scale = row.layer.sublayerTransform.m11;
    CGAffineTransform zoom = scale > 0.5 && scale < 1.5 ? CGAffineTransformMakeScale(scale, scale) : CGAffineTransformIdentity;
    CGPoint centre = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (card.hidden) card.hidden = NO;
    if (!CGAffineTransformEqualToTransform(card.transform, zoom)) card.transform = zoom;
    if (!CGSizeEqualToSize(card.bounds.size, rect.size)) {
        card.bounds = (CGRect){CGPointZero, rect.size};
        if ([card isKindOfClass:UIVisualEffectView.class]) SGShapeGlass(card, entry.radius, NO);
        else card.layer.cornerRadius = entry.radius;
    }
    if (!CGPointEqualToPoint(card.center, centre)) card.center = centre;
    [CATransaction commit];
}

void SGRGlassSheetCard(UIScrollView *list, UIView *row, CGRect frame, CGFloat radius, BOOL wanted) {
    if (!list || !row) return;
    wanted = wanted && frame.size.width >= 1 && frame.size.height >= 1;
    SGRGlassSheet *sheet = sheetOf(list, wanted);
    if (!sheet) return;
    SGRSheetCard *entry = [sheet.cards objectForKey:row];
    if (entry && (!wanted || entry.look != SGRGlassCardLook())) {
        [entry.card removeFromSuperview];
        [sheet.cards removeObjectForKey:row];
        entry = nil;
    }
    if (!wanted) return;
    if (!entry) {
        entry = [SGRSheetCard new];
        entry.card = SGRGlassNewCard();
        entry.look = SGRGlassCardLook();
        entry.card.hidden = YES;
        [sheet.container.contentView addSubview:entry.card];
        [sheet.cards setObject:entry forKey:row];
    }
    entry.frame = frame;
    entry.radius = radius;
    keepContainer(sheet, list);
    place(sheet, list, row, entry);
}

void SGRGlassSheetMirrorEntrance(UIScrollView *list, UIView *row) {
    SGRSheetCard *entry = [sheetOf(list, NO).cards objectForKey:row];
    if (!entry) return;
    CAAnimation *enter = [row.layer animationForKey:SGREntranceKey];
    if (!enter || [entry.card.layer animationForKey:SGREntranceKey]) return;
    [entry.card.layer addAnimation:[enter copy] forKey:SGREntranceKey];
}

void SGRGlassSheetFollow(UIScrollView *list) {
    SGRGlassSheet *sheet = sheetOf(list, NO);
    if (!sheet) return;
    UIVisualEffectView *container = sheet.container;
    if (!SGRGlassGrouped()) {
        // Switched off, or the glass spared: each row makes a card of its own again on its next pass.
        if (!container.superview && !sheet.cards.count) return;
        for (UIView *row in sheet.cards) [row setNeedsLayout];
        for (UIView *card in [container.contentView.subviews copy]) [card removeFromSuperview];
        [sheet.cards removeAllObjects];
        [container removeFromSuperview];
        return;
    }
    if (!sheet.cards.count && !container.contentView.subviews.count) {
        if (container.superview) [container removeFromSuperview];
        return;
    }
    keepContainer(sheet, list);
    NSHashTable<UIView *> *live = [NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
    for (UIView *row in sheet.cards) {
        SGRSheetCard *entry = [sheet.cards objectForKey:row];
        if (!entry) continue;
        [live addObject:entry.card];
        place(sheet, list, row, entry);
    }
    // A row that is gone took its entry with it; its card is not left where it last was.
    for (UIView *card in [container.contentView.subviews copy]) {
        if (![live containsObject:card]) [card removeFromSuperview];
    }
}
