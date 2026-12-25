#import "Show.h"

@interface Show () <UIScrollViewDelegate>
@end

@implementation Show {
    NSString *_name;
    UIImage *_image;
    UIScrollView *_scroll;
    UIImageView *_picture;
    UIStackView *_buttons;
    CGRect _fitted;
}

+ (void)file:(NSData *)file named:(NSString *)name over:(UIViewController *)page {
    UIImage *image = [UIImage imageWithData:file];
    if (!image || image.size.width < 1 || image.size.height < 1 || page.presentedViewController) return;
    [page.view endEditing:YES];
    Show *show = [Show new];
    show->_name = name;
    show->_image = image;
    show.modalPresentationStyle = UIModalPresentationFullScreen;
    show.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    [page presentViewController:show animated:YES completion:nil];
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    _scroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _scroll.delegate = self;
    _scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _scroll.showsVerticalScrollIndicator = _scroll.showsHorizontalScrollIndicator = NO;
    _scroll.decelerationRate = UIScrollViewDecelerationRateFast;
    [self.view addSubview:_scroll];
    _picture = [[UIImageView alloc] initWithImage:_image];
    _picture.isAccessibilityElement = YES;
    _picture.accessibilityLabel = _name;
    [_scroll addSubview:_picture];
    UITapGestureRecognizer *twice = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(closer:)];
    twice.numberOfTapsRequired = 2;
    [_scroll addGestureRecognizer:twice];
    UISwipeGestureRecognizer *down = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swiped)];
    down.direction = UISwipeGestureRecognizerDirectionDown;
    [_scroll addGestureRecognizer:down];
    _buttons = [[UIStackView alloc] initWithArrangedSubviews:@[[self button:@"square.and.arrow.up" named:@"Share" does:@selector(share:)], [self button:@"xmark" named:@"Close" does:@selector(close)]]];
    _buttons.spacing = 10;
    _buttons.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_buttons];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_buttons.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
        [_buttons.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
    ]];
}

- (UIButton *)button:(NSString *)symbol named:(NSString *)name does:(SEL)what {
    UIButtonConfiguration *look = [UIButtonConfiguration filledButtonConfiguration];
    if (@available(iOS 26, *)) look = [UIButtonConfiguration glassButtonConfiguration];
    else look.baseBackgroundColor = [UIColor colorWithWhite:0.2 alpha:0.9];
    look.baseForegroundColor = UIColor.whiteColor;
    look.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    look.image = [UIImage systemImageNamed:symbol];
    UIButton *button = [UIButton buttonWithConfiguration:look primaryAction:nil];
    button.accessibilityLabel = name;
    [button addTarget:self action:what forControlEvents:UIControlEventTouchUpInside];
    [button.widthAnchor constraintGreaterThanOrEqualToConstant:46].active = YES;
    [button.heightAnchor constraintEqualToConstant:46].active = YES;
    return button;
}

/// Also after the phone was folded or turned: then the picture is whole again.
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    // Next to the clock and the camera, not under them. Made larger, it may use the whole screen.
    CGRect clear = self.view.safeAreaLayoutGuide.layoutFrame;
    CGSize room = clear.size;
    if (CGRectEqualToRect(clear, _fitted) || room.width < 1 || room.height < 1) return;
    _fitted = clear;
    _scroll.zoomScale = 1;
    _scroll.frame = self.view.bounds;
    CGFloat by = MIN(room.width / _image.size.width, room.height / _image.size.height);
    // A small picture is not blown up by itself.
    by = MIN(by, 2);
    _picture.frame = CGRectMake(0, 0, _image.size.width * by, _image.size.height * by);
    _scroll.contentSize = _picture.frame.size;
    _scroll.minimumZoomScale = 1;
    // Up to three points for each dot, and always far enough to be worth it.
    _scroll.maximumZoomScale = MAX(4, 3 / by);
    [self centre];
    _scroll.contentOffset = CGPointMake(-_scroll.contentInset.left, -_scroll.contentInset.top);
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scroll { return _picture; }
- (void)scrollViewDidZoom:(UIScrollView *)scroll { [self centre]; }

- (void)centre {
    CGSize whole = _scroll.bounds.size, size = _picture.frame.size;
    CGFloat x = MAX(0, (_fitted.size.width - size.width) / 2), y = MAX(0, (_fitted.size.height - size.height) / 2);
    _scroll.contentInset = UIEdgeInsetsMake(CGRectGetMinY(_fitted) + y, CGRectGetMinX(_fitted) + x, whole.height - CGRectGetMaxY(_fitted) + y, whole.width - CGRectGetMaxX(_fitted) + x);
}

- (void)closer:(UITapGestureRecognizer *)tap {
    if (_scroll.zoomScale > 1.01) { [_scroll setZoomScale:1 animated:YES]; return; }
    CGPoint at = [tap locationInView:_picture];
    CGFloat by = MIN(3, _scroll.maximumZoomScale);
    CGSize part = CGSizeMake(_scroll.bounds.size.width / by, _scroll.bounds.size.height / by);
    [_scroll zoomToRect:CGRectMake(at.x - part.width / 2, at.y - part.height / 2, part.width, part.height) animated:YES];
}

- (void)swiped { if (_scroll.zoomScale <= 1.01) [self close]; }
- (BOOL)accessibilityPerformEscape { [self close]; return YES; }
- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)share:(UIButton *)button {
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[_image] applicationActivities:nil];
    share.popoverPresentationController.sourceView = button;
    [self presentViewController:share animated:YES completion:nil];
}

- (NSArray<UIKeyCommand *> *)keyCommands { return @[[UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(close)]]; }
- (BOOL)canBecomeFirstResponder { return YES; }
@end
