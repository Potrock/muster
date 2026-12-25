// The app without its screen: the Blood state on the main thread, the line to the server on a thread
// of its own, and what both need from iOS. It also runs when iOS wakes the app in the background.
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>

/// What the screen has to give. `at` is what `muster_fit` in bridge.blood reads, in sixteenths of a point.
typedef struct { int32_t at[14]; uint32_t scale, dark; } Room;
enum { RoomWidth, RoomHeight, RoomTop, RoomBottom, RoomLeft, RoomRight, RoomKeyboard, RoomClock, RoomRail, RoomFold, RoomUpright, RoomFrom, RoomTo, RoomBent };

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
/// The camera in Muster saw this code.
- (void)scanned:(NSString *)link;
/// So many pictures for the message are on their way. Each comes with one -attach:small:, which is empty when there was none.
- (void)coming:(NSInteger)count;
- (void)attach:(NSData *)file small:(NSData *)small;
/// iOS said where Apple finds this phone.
- (void)foundBy:(NSData *)token;
/// Does what somebody chose on a notification, and calls back once the server knows.
- (void)respond:(UNNotificationResponse *)response done:(void (^)(void))done;
/// Returns NO when nothing about it changed.
- (BOOL)fit:(Room)room;
/// Tells the app again what the person asked iOS for: less that shows through, less that moves, more contrast.
- (void)heed;
/// Checks for a fault in Blood. The state is gone after one, so this starts over from the keychain.
- (BOOL)recover;
@end
