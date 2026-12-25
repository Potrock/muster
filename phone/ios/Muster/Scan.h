// Muster's own camera, for the code a Mac shows.
#import <UIKit/UIKit.h>

@interface Scan : UIViewController
/// Looks for a code from Muster, and gives its link once. It closes itself.
+ (void)over:(UIViewController *)page found:(void (^)(NSString *link))found;
@end
