// The glass under what floats. Blood draws the page into the layer at the bottom and the words and icons on
// the glass into one of its own at the top. Between the two, this puts the glass iOS makes itself.
#import <UIKit/UIKit.h>

@interface Glass : UIView
/// Whether there is glass: iOS has it since 26, and nobody asked for less of what shows through.
@property(class, readonly) BOOL wanted;
/// Puts glass at `count` places. Each has its left, top, width, height, corner radius and strength in `at`.
/// Returns whether any of them is new or moved.
- (BOOL)lay:(const float *)at count:(NSUInteger)count;
@end

/// The layer above the glass. Fingers pass through it, as they do through the glass.
@interface Above : UIView
@end
