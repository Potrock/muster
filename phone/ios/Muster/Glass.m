#import "Glass.h"
#import <QuartzCore/CAMetalLayer.h>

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
    NSData *now = [NSData dataWithBytes:at length:count * 5 * sizeof(float)];
    if ([now isEqual:_laid]) return NO;
    _laid = now;
    if (@available(iOS 26, *)) [UIView performWithoutAnimation:^{
        while (self->_panes.count < count) {
            UIGlassEffect *glass = [UIGlassEffect effectWithStyle:UIGlassEffectStyleRegular];
            // Left alone, dark glass turns a milky grey that stands out from the page.
            glass.tintColor = [UIColor colorWithDynamicProvider:^(UITraitCollection *t) {
                return t.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithRed:0x20 / 255.0 green:0x27 / 255.0 blue:0x2A / 255.0 alpha:0.7] : UIColor.clearColor;
            }];
            UIVisualEffectView *pane = [[UIVisualEffectView alloc] initWithEffect:glass];
            [self addSubview:pane];
            [self->_panes addObject:pane];
        }
        for (NSUInteger i = 0; i < self->_panes.count; i++) {
            UIVisualEffectView *pane = self->_panes[i];
            pane.hidden = i >= count;
            if (pane.hidden) continue;
            const float *p = at + i * 5;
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
