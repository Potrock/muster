#import "Scan.h"
#import <AVFoundation/AVFoundation.h>

@interface Scan () <AVCaptureMetadataOutputObjectsDelegate>
@end

@implementation Scan {
    void (^_found)(NSString *);
    AVCaptureSession *_session;
    AVCaptureVideoPreviewLayer *_view;
    AVCaptureDeviceRotationCoordinator *_upright;
    dispatch_queue_t _queue;
    UILabel *_words;
    UIButton *_settings;
}

+ (void)over:(UIViewController *)page found:(void (^)(NSString *))found {
    if (page.presentedViewController) return;
    Scan *scan = [Scan new];
    scan->_found = found;
    scan.modalPresentationStyle = UIModalPresentationFullScreen;
    [page presentViewController:scan animated:YES completion:nil];
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    _queue = dispatch_queue_create("app.muster.scan", DISPATCH_QUEUE_SERIAL);
    _words = [UILabel new];
    _words.textColor = UIColor.whiteColor;
    _words.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    _words.adjustsFontForContentSizeCategory = YES;
    _words.numberOfLines = 0;
    _words.textAlignment = NSTextAlignmentCenter;
    // Whatever the camera sees passes behind the words.
    _words.layer.shadowOpacity = 0.6;
    _words.layer.shadowRadius = 6;
    _words.layer.shadowOffset = CGSizeZero;
    _settings = [self button:@"Open Settings" does:@selector(openSettings)];
    _settings.hidden = YES;
    UIStackView *all = [[UIStackView alloc] initWithArrangedSubviews:@[_words, _settings, [self button:@"Cancel" does:@selector(close)]]];
    all.axis = UILayoutConstraintAxisVertical;
    all.alignment = UIStackViewAlignmentCenter;
    all.spacing = 14;
    all.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:all];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [all.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-24],
        [all.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [all.widthAnchor constraintLessThanOrEqualToAnchor:safe.widthAnchor constant:-48],
        [all.widthAnchor constraintLessThanOrEqualToConstant:420],
    ]];
    [self say:@"On your Mac, press the phone next to your name in Muster, and point the camera at the code."];
    [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL ok) { dispatch_async(dispatch_get_main_queue(), ^{ [self allowed:ok]; }); }];
}

- (UIButton *)button:(NSString *)name does:(SEL)what {
    UIButtonConfiguration *look = [UIButtonConfiguration filledButtonConfiguration];
    if (@available(iOS 26, *)) look = [UIButtonConfiguration glassButtonConfiguration];
    else look.baseBackgroundColor = [UIColor colorWithWhite:0.2 alpha:0.9];
    look.baseForegroundColor = UIColor.whiteColor;
    look.buttonSize = UIButtonConfigurationSizeLarge;
    look.title = name;
    UIButton *button = [UIButton buttonWithConfiguration:look primaryAction:nil];
    [button addTarget:self action:what forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)say:(NSString *)words {
    if ([_words.text isEqualToString:words]) return;
    _words.text = words;
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, words);
}

- (void)allowed:(BOOL)ok {
    if (!ok) {
        _settings.hidden = NO;
        [self say:@"Muster may not use the camera. You can allow it in Settings, or type the address and your access key instead."];
        return;
    }
    AVCaptureDevice *camera = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
    AVCaptureDeviceInput *in = camera ? [AVCaptureDeviceInput deviceInputWithDevice:camera error:NULL] : nil;
    AVCaptureMetadataOutput *out = [AVCaptureMetadataOutput new];
    AVCaptureSession *session = [AVCaptureSession new];
    if (!in || ![session canAddInput:in] || ![session canAddOutput:out]) { [self say:@"The camera cannot be used right now."]; return; }
    [session addInput:in];
    [session addOutput:out];
    [out setMetadataObjectsDelegate:self queue:dispatch_get_main_queue()];
    if (![out.availableMetadataObjectTypes containsObject:AVMetadataObjectTypeQRCode]) { [self say:@"The camera cannot be used right now."]; return; }
    out.metadataObjectTypes = @[AVMetadataObjectTypeQRCode];
    _session = session;
    _view = [AVCaptureVideoPreviewLayer layerWithSession:session];
    _view.videoGravity = AVLayerVideoGravityResizeAspectFill;
    _view.frame = self.view.bounds;
    [self.view.layer insertSublayer:_view atIndex:0];
    _upright = [[AVCaptureDeviceRotationCoordinator alloc] initWithDevice:camera previewLayer:_view];
    [self.view setNeedsLayout];
    // Starting takes a moment, and would hold up the screen.
    dispatch_async(_queue, ^{ [session startRunning]; });
}

/// Also after the phone was folded or turned.
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [CATransaction begin];
    CATransaction.disableActions = YES;
    _view.frame = self.view.bounds;
    CGFloat angle = _upright.videoRotationAngleForHorizonLevelPreview;
    if (_upright && [_view.connection isVideoRotationAngleSupported:angle]) _view.connection.videoRotationAngle = angle;
    [CATransaction commit];
}

- (void)captureOutput:(AVCaptureOutput *)output didOutputMetadataObjects:(NSArray<AVMetadataObject *> *)objects fromConnection:(AVCaptureConnection *)connection {
    for (AVMetadataObject *o in objects) {
        if (![o isKindOfClass:AVMetadataMachineReadableCodeObject.class] || !_found) continue;
        NSString *link = ((AVMetadataMachineReadableCodeObject *)o).stringValue;
        if (![link hasPrefix:@"muster://"]) { [self say:@"That is not a code from Muster."]; continue; }
        void (^found)(NSString *) = _found;
        _found = nil;
        [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
        [self dismissViewControllerAnimated:YES completion:^{ found(link); }];
    }
}

- (void)close {
    _found = nil;
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)openSettings { [UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil]; }

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    AVCaptureSession *session = _session;
    _session = nil;
    if (session) dispatch_async(_queue, ^{ [session stopRunning]; });
}
@end
