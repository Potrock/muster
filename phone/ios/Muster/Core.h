// The app without its screen: the Blood state on the main thread, the line to the server on a thread
// of its own, and what both need from iOS. It also runs when iOS wakes the app in the background.
#import <UIKit/UIKit.h>

@protocol CoreScreen <NSObject>
/// Something changed. Returns NO when nothing can be drawn now.
- (BOOL)refresh;
/// What the app wants from the screen after an event.
- (void)take:(NSDictionary *)wants;
@end

@interface Core : NSObject
@property(class, readonly) Core *shared;
/// The handle of the app's state. Only for the main thread.
@property(nonatomic, readonly) uint64_t app;
@property(nonatomic, weak) id<CoreScreen> screen;
- (void)start;
/// Hands on the jobs and wishes the last event left behind.
- (void)tend;
/// Says whether somebody is looking.
- (void)setActive:(BOOL)active;
/// Asks the server once, and calls back when the answer is in.
- (void)look:(void (^)(void))done;
- (void)follow:(NSString *)link;
/// The size of what the screen has to give, in points.
- (void)fitTop:(CGFloat)top bottom:(CGFloat)bottom keyboard:(CGFloat)keyboard scale:(CGFloat)scale dark:(BOOL)dark;
/// Checks for a fault in Blood. The state is gone after one, so this starts over from the keychain.
- (BOOL)recover;
@end
