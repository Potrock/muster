// Where Blood draws, what fingers do to it, and the text fields of iOS over it.
#import <UIKit/UIKit.h>
#import "Core.h"

@interface Screen : UIView <CoreScreen>
/// Nothing may be drawn while the app is in the background.
@property(nonatomic) BOOL asleep;
/// One finger, in points.
- (void)press:(CGPoint)at;
- (void)drag:(CGPoint)at time:(NSTimeInterval)time;
- (void)lift:(CGPoint)at time:(NSTimeInterval)time;
@end

@interface ScreenController : UIViewController
@property(nonatomic, readonly) Screen *screen;
@end
