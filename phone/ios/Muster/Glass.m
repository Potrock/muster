#import "Glass.h"
#import <QuartzCore/CAMetalLayer.h>

// Without a colour of its own, the way Apple means it for what floats over a page. What is `quiet` takes on the
// dark of the page, where plain glass makes a light slab of something that wide. Over a light page it already fits.
static UIVisualEffect *glass(BOOL quiet) API_AVAILABLE(ios(26)) {
    UIGlassEffect *glass = [UIGlassEffect effectWithStyle:UIGlassEffectStyleRegular];
    if (quiet) glass.tintColor = [UIColor colorWithDynamicProvider:^(UITraitCollection *now) {
        return now.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:0.21 alpha:0.74] : UIColor.clearColor;
    }];
    return glass;
}

@implementation Glass {
    NSMutableArray<UIVisualEffectView *> *_panes;
    NSData *_laid;
}

+ (BOOL)wanted {
    if (@available(iOS 26, *)) return !UIAccessibilityIsReduceTransparencyEnabled();
    return NO;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO;
    _panes = [NSMutableArray array];
    return self;
}

- (BOOL)lay:(const float *)at count:(NSUInteger)count {
    NSData *now = [NSData dataWithBytes:at length:count * 6 * sizeof(float)];
    if ([now isEqual:_laid]) return NO;
    _laid = now;
    if (@available(iOS 26, *)) [UIView performWithoutAnimation:^{
        while (self->_panes.count < count) {
            UIVisualEffectView *pane = [[UIVisualEffectView alloc] initWithEffect:glass(NO)];
            [self addSubview:pane];
            [self->_panes addObject:pane];
        }
        for (NSUInteger i = 0; i < self->_panes.count; i++) {
            UIVisualEffectView *pane = self->_panes[i];
            pane.hidden = i >= count;
            if (pane.hidden) continue;
            const float *p = at + i * 6;
            BOOL quiet = p[5] < 1;
            if (quiet != (pane.tag == 1)) {
                pane.tag = quiet;
                pane.effect = glass(quiet);
            }
            pane.frame = CGRectMake(p[0], p[1], p[2], p[3]);
            // Fixed corners bulge where they meet, so what is round all the way says so.
            pane.cornerConfiguration = p[4] * 2 >= MIN(p[2], p[3]) - 1 ? [UICornerConfiguration capsuleConfiguration]
                                                                         : [UICornerConfiguration configurationWithUniformRadius:[UICornerRadius fixedRadius:p[4]]];
        }
        [self layoutIfNeeded];
    }];
    return YES;
}
@end

@implementation Above
+ (Class)layerClass { return CAMetalLayer.class; }

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO;
    return self;
}
@end
