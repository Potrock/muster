#import "Slide.h"

@implementation Slide {
    __weak UIView<Slides> *_on;
}

- (instancetype)initOn:(UIView<Slides> *)view in:(UIView *)room {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _on = view;
    self.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.showsVerticalScrollIndicator = self.showsHorizontalScrollIndicator = NO;
    self.scrollsToTop = NO;
    self.isAccessibilityElement = NO;
    self.accessibilityElementsHidden = YES;
    [room addSubview:self];
    // The fingers land on the page, which has its own things to press, so that is where iOS has to look for them.
    [view addGestureRecognizer:self.panGestureRecognizer];
    return self;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event { return nil; }

// iOS also says it is tracking after a touch that was not for this one, and goes on saying so.
- (BOOL)moving { return self.panGestureRecognizer.numberOfTouches > 0 || self.dragging || self.decelerating; }

- (void)fit:(CGRect)frame at:(CGFloat)at most:(CGFloat)most {
    // Only what a finger does is news.
    self.delegate = nil;
    self.frame = frame;
    [self stretch:most];
    self.contentOffset = CGPointMake(0, at);
    self.delegate = _on;
}

- (void)stretch:(CGFloat)most {
    CGSize size = CGSizeMake(self.bounds.size.width, self.bounds.size.height + most);
    if (!CGSizeEqualToSize(size, self.contentSize)) self.contentSize = size;
}

- (void)stop {
    self.panGestureRecognizer.enabled = NO;
    self.panGestureRecognizer.enabled = YES;
    [self setContentOffset:self.contentOffset animated:NO];
}

- (void)settle {
    CGFloat most = MAX(0, self.contentSize.height - self.bounds.size.height);
    [self setContentOffset:CGPointMake(0, MIN(MAX(self.contentOffset.y, 0), most)) animated:NO];
}

// ---- iOS asks the scroll view about its own recogniser ----

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    return g != self.panGestureRecognizer || [_on slide:self takes:touch];
}

/// A page that runs is stopped by any touch it hears of, even one it is not going to get.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveEvent:(UIEvent *)event {
    if (g != self.panGestureRecognizer || !self.decelerating || event.type != UIEventTypeTouches) return YES;
    for (UITouch *touch in event.allTouches) if (touch.phase == UITouchPhaseBegan && [_on slide:self takes:touch]) return YES;
    return NO;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (g != self.panGestureRecognizer) return [super gestureRecognizerShouldBegin:g];
    return [_on slide:self begins:[self.panGestureRecognizer translationInView:_on]] && [super gestureRecognizerShouldBegin:g];
}
@end
