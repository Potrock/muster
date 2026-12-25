// iOS's own scrolling for a page that Blood draws. It shows nothing itself: it follows the fingers, runs on,
// and bounces, and says where the page should be.
#import <UIKit/UIKit.h>

@class Slide;

@protocol Slides <UIScrollViewDelegate>
/// Whether a touch that begins here is for this one.
- (BOOL)slide:(Slide *)slide takes:(UITouch *)touch;
/// Whether the page may go with a finger that has moved this far.
- (BOOL)slide:(Slide *)slide begins:(CGPoint)way;
@end

@interface Slide : UIScrollView
/// Moves with fingers that land on `view`, and sits in `room`. It is no part of the page itself, which would be
/// laid out anew whenever this takes over another list, and forget what is being pressed.
- (instancetype)initOn:(UIView<Slides> *)view in:(UIView *)room;
/// The list it moves.
@property(nonatomic) uint64_t list;
/// Whether a finger is on it, or it still moves after one.
@property(nonatomic, readonly) BOOL moving;
/// Takes over where the list is now: its place in the window, how far it is moved and how far it can be.
- (void)fit:(CGRect)frame at:(CGFloat)at most:(CGFloat)most;
/// The list got longer or shorter meanwhile.
- (void)stretch:(CGFloat)most;
- (void)stop;
/// Ends a run where it is, or at the end it is past. A finger on it can still go either way.
- (void)settle;
@end
