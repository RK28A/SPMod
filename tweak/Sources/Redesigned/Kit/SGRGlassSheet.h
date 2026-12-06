// A test (branch opti-glass): the cards of glass behind a list's rows drawn by one container, not one each.
//
// A pane of Liquid Glass reads what is behind it and renders it again whenever that moves, each pane for
// itself: a playlist on glass is a dozen of them over a moving background, redrawn on every frame of a scroll.
// The system's glass container (UIGlassContainerEffect) renders the glass inside it together, reading the
// background once. So the cards leave their rows for one container laid in the list behind them, the size of
// the list's window and following its scroll, and each card is put where its row is on every pass of the
// list. The look is the same card in the same place; what it costs is what the test is for.
//
// Main thread, on the list's and the rows' layout passes.
#import <UIKit/UIKit.h>

// On unless switched off (Performance > Glass rows drawn together). Read on every pass, so it applies at once.
#define SGRKeyGlassGrouped @"spotifyglass.redesign.glass.grouped"

// Whether the rows' cards go to the container now: the switch, a system that has the container, and a style
// that is glass at all.
BOOL SGRGlassGrouped(void);
// The card for `row` of `list`, at `frame` in the row's own coordinates; not `wanted` takes it away.
void SGRGlassSheetCard(UIScrollView *list, UIView *row, CGRect frame, CGFloat radius, BOOL wanted);
// The row's entrance (SGREntrance) played on its card as well, once it has been added to the row.
void SGRGlassSheetMirrorEntrance(UIScrollView *list, UIView *row);
// From the list's own pass: the container kept over the list's window and every card on its row.
void SGRGlassSheetFollow(UIScrollView *list);
