// Pictures for a message: from the photo library, the camera or the clipboard.
#import <UIKit/UIKit.h>

@interface Pick : NSObject
/// Lets the person choose up to `most` pictures, or take one. `at` is the place in `page` that was pressed.
+ (void)over:(UIViewController *)page at:(CGPoint)at most:(NSInteger)most;
/// Whether there are pictures on the clipboard, and nothing to read. Asking does not look at them.
@property(class, readonly) BOOL canPaste;
+ (void)paste:(NSInteger)most;
@end
