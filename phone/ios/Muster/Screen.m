#import "Screen.h"
#import "BloodApp.h"
#import "Glass.h"
#import "Scan.h"
#import "ui_abi.h"
#import <QuartzCore/CAMetalLayer.h>

// What Blood is told, with places in sixteenths of a point and times in nanoseconds.
enum { Tick = 1, Resize, Move, Down, Up, Scroll };
// What it answers.
enum { WantsFrame = 1, WantsJobs = 2, WantsTend = 4, WantsClock = 8 };
// The text fields, in the order Blood has them.
enum {
    Composer, Address, Key, Find, Title, ChannelName, LabelText, WatchPrompt, LoginCode,
    NewName, FolderPath, ProjectName, ProjectMark, Base, Setup, PersonName, PersonHandle, ServerName, ThreadTitle, FindArchive,
    ActionName0, ActionCommand0, ActionName1, ActionCommand1, ActionName2, ActionCommand2,
    ActionName3, ActionCommand3, ActionName4, ActionCommand4, ActionName5, ActionCommand5, FieldCount
};

// The commands of a project take turns: a name, then what it runs.
static BOOL isActionName(int i) { return i >= ActionName0 && i < FieldCount && (i - ActionName0) % 2 == 0; }
static BOOL isActionCommand(int i) { return i > ActionName0 && i < FieldCount && (i - ActionName0) % 2 == 1; }

static int32_t fixed(CGFloat x) { return (int32_t)lrint(x * 16); }

@class Screen;
// The screen Blood is drawing on right now. The functions it calls back only mean this one.
static __unsafe_unretained Screen *drawing;

@interface Node : UIAccessibilityElement
@property(nonatomic) uint64_t node;
@end

@interface Screen () <UITextFieldDelegate, UITextViewDelegate>
@property(nonatomic, readonly) UiMetal *metal;
/// Whether a frame was lost and has to be drawn again.
@property(nonatomic) BOOL retry;
/// Whether a text field of iOS is on the page.
@property(nonatomic, readonly) BOOL typing;
/// Whether something iOS draws moves with the page, and whether a picture has to appear together with one of those.
@property(nonatomic, readonly) BOOL shifting;
@property(nonatomic, readonly) BOOL joined;
/// The page has `count` things on it now, at least one of them new or changed.
- (void)changed:(uint64_t)count;
- (void)pressNode:(uint64_t)node;
@end

@implementation Node
- (BOOL)accessibilityActivate {
    if (!(self.accessibilityTraits & UIAccessibilityTraitButton) || (self.accessibilityTraits & UIAccessibilityTraitNotEnabled)) return NO;
    [(Screen *)self.accessibilityContainer pressNode:_node];
    return YES;
}
@end

@implementation Screen {
    CADisplayLink *_link;
    NSTimer *_clock;
    CGSize _size;
    CGFloat _scale;
    BOOL _sending;
    Glass *_glass;
    Above *_above;
    // Whether glass moved with the last picture, so that the next one has to keep step with it.
    BOOL _shifting;
    // Whether only what scrolls or spins can be different in the next picture.
    BOOL _steady;
    // Where a finger that goes back starts, from the left, or -1.
    CGFloat _back;
    uint32_t _wants;
    // Each field sits in a window of its own that cuts it off where the page is covered.
    UIView *_windows[FieldCount];
    UIView *_fields[FieldCount];
    BOOL _shown[FieldCount];
    // The keyboard's edge, followed while it moves, as the hinge is.
    UIView *_edge;
    NSTimeInterval _followUntil;
    // What is on the page, for VoiceOver and Voice Control.
    // It is only read when iOS asks.
    BOOL _untold;
    uint64_t _count;
    NSArray *_elements;
    NSDictionary<NSString *, Node *> *_nodes;
    // The finger, and how the page goes on after it.
    __weak UITouch *_finger;
    CGPoint _origin, _last;
    BOOL _dragging, _sideways, _caught;
    CGFloat _speed;
    // The list that moves.
    uint64_t _list;
    NSTimeInterval _at;
}

+ (Class)layerClass { return CAMetalLayer.class; }

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.multipleTouchEnabled = NO;
    _glass = [Glass new];
    _above = [Above new];
    [self addSubview:_glass];
    [self addSubview:_above];
    _edge = [UIView new];
    _edge.userInteractionEnabled = NO;
    _edge.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_edge];
    [NSLayoutConstraint activateConstraints:@[
        [_edge.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_edge.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_edge.widthAnchor constraintEqualToConstant:1],
        [_edge.bottomAnchor constraintEqualToAnchor:self.keyboardLayoutGuide.topAnchor],
    ]];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(keyboardMoves:) name:UIKeyboardWillChangeFrameNotification object:nil];
    for (NSNotificationName name in @[UIAccessibilityReduceTransparencyStatusDidChangeNotification, UIAccessibilityReduceMotionStatusDidChangeNotification, UIAccessibilityDarkerSystemColorsStatusDidChangeNotification])
        [center addObserver:self selector:@selector(heed) name:name object:nil];
    if (@available(iOS 27.1, *)) {
        __weak Screen *weak = self;
        [self addInteraction:[[UIHingeInteraction alloc] initWithUpdateHandler:^(UIHingeInteraction *hinge, UIHingeInteractionUpdate *update) { [weak follow:0.5]; }]];
        [self registerForTraitChanges:UITraitCollection.systemTraitsAffectingVerticalBarEdge withTarget:self action:@selector(fitAndDraw)];
    }
    [self registerForTraitChanges:@[UITraitUserInterfaceStyle.class, UITraitPreferredContentSizeCategory.class] withTarget:self action:@selector(fitAndDraw)];
    return self;
}

- (void)dealloc {
    if (_metal) ui_metal_destroy(_metal);
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [_link invalidate];
    _link = nil;
    [_clock invalidate];
    _clock = nil;
    if (!self.window) return;
    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    _link.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    __weak Screen *weak = self;
    __block int seconds = 0;
    _clock = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *timer) {
        Screen *me = weak;
        if (!me || me.asleep) return;
        // A running clock needs every second. "4m ago" does not.
        if (!(me->_wants & WantsClock) && ++seconds % 20) return;
        muster_second(Core.shared.app);
        [me refresh];
    }];
}

- (void)setAsleep:(BOOL)asleep {
    _asleep = asleep;
    _link.paused = asleep;
    _speed = 0;
    if (asleep) [self let];
    else [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self fit];
    CGSize size = CGSizeMake(floor(self.bounds.size.width), floor(self.bounds.size.height));
    // iOS says where the hinge and the clock are a moment after the size.
    if (!CGSizeEqualToSize(size, _size)) [self follow:0.5];
    CGFloat scale = self.window.screen.scale;
    if (_asleep || !self.window || size.width < 1 || size.height < 1 || scale <= 0) return;
    if (!_metal) {
        _metal = ui_metal_create((__bridge void *)self.layer, size.width, size.height, scale, false);
        if (!_metal) { NSLog(@"Muster: this device cannot draw with Metal"); return; }
        [self slant];
    } else if (!CGSizeEqualToSize(size, _size) || scale != _scale) {
        ui_metal_resize(_metal, size.width, size.height, scale);
    }
    _size = size;
    _scale = scale;
    [UIView performWithoutAnimation:^{ self->_glass.frame = self->_above.frame = self.bounds; }];
    [self glaze];
    [self send:Resize a:fixed(size.width) b:fixed(size.height)];
}

- (void)safeAreaInsetsDidChange {
    [super safeAreaInsetsDidChange];
    [self setNeedsLayout];
}

- (void)fitAndDraw {
    [self fit];
    [self refresh];
}

- (BOOL)fit {
    CGFloat w = floor(self.bounds.size.width), h = floor(self.bounds.size.height);
    if (w < 1 || h < 1) return NO;
    CALayer *edge = _edge.layer.presentationLayer ?: _edge.layer;
    // The window may have been told to be light or dark. The scene around it still says what the device is.
    UITraitCollection *device = self.window.windowScene.traitCollection ?: self.traitCollection;
    CGFloat scale = [UIFontMetrics.defaultMetrics scaledValueForValue:17 compatibleWithTraitCollection:self.traitCollection] / 17;
    UIEdgeInsets safe = self.safeAreaInsets;
    Room room = {{fixed(w), fixed(h), fixed(safe.top), fixed(safe.bottom), fixed(safe.left), fixed(safe.right), fixed(MAX(0, h - CGRectGetMaxY(edge.frame)))},
                 (uint32_t)lrint(MIN(MAX(scale, 0.85), 1.6) * 1000), device.userInterfaceStyle == UIUserInterfaceStyleDark};
    if (@available(iOS 27.1, *)) {
        BOOL rail = self.traitCollection.verticalBarEdge == UIVerticalBarEdgeTrailing;
        CGFloat clock = w, reach = 0;
        for (UIViewReservedRegion *r in [self reservedRegionsOfKind:UIViewReservedRegionKind.occlusionRegionKind options:0]) {
            if (!r.active || CGRectGetMinY(r.frame) > 100) continue;
            clock = MIN(clock, CGRectGetMinX(r.frame));
            if (CGRectGetMaxX(r.frame) > w - safe.right) reach = MAX(reach, CGRectGetMaxY(r.frame));
        }
        if (clock < w) room.at[RoomClock] = fixed(clock);
        if (rail) room.at[RoomRail] = fixed(MAX(reach, 1));
        // A hinge has room to spare even when the phone lies flat, so it is where pages part.
        UIViewReservedRegion *fold = [self reservedRegionsOfKind:UIViewReservedRegionKind.divisionRegionKind options:UIViewReservedRegionQueryOptionsIncludeInactive].firstObject;
        if (fold) {
            BOOL upright = fold.frame.size.height > fold.frame.size.width;
            room.at[RoomFold] = 1;
            room.at[RoomUpright] = upright;
            room.at[RoomFrom] = fixed(upright ? CGRectGetMinX(fold.frame) : CGRectGetMinY(fold.frame));
            room.at[RoomTo] = fixed(upright ? CGRectGetMaxX(fold.frame) : CGRectGetMaxY(fold.frame));
            room.at[RoomBent] = fold.active;
        }
    }
    return [Core.shared fit:room];
}

- (void)keyboardMoves:(NSNotification *)note { [self follow:[note.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue] + 0.35]; }

/// Looks at every frame for a while, because something moves that iOS does not report as it goes.
- (void)follow:(NSTimeInterval)time {
    _followUntil = MAX(_followUntil, CACurrentMediaTime() + time);
    if (!_asleep) _link.paused = NO;
}

// ---- drawing ----

/// Gives what floats a layer of its own above the glass, or puts everything back into one.
- (void)glaze {
    if (!_metal) return;
    BOOL glass = Glass.wanted;
    _glass.hidden = _above.hidden = !glass;
    ui_metal_set_overlay_layer(_metal, glass ? (__bridge void *)_above.layer : NULL);
    // With two, a finger that moves the page waits for the picture before.
    if (glass) ((CAMetalLayer *)_above.layer).maximumDrawableCount = 3;
}

- (void)heed {
    [Core.shared heed];
    [self glaze];
    [self refresh];
}

/// Moves the glass to where the picture that was just drawn has it.
- (void)settle {
    float at[16 * 6];
    _shifting = !_glass.hidden && [_glass lay:at count:muster_glass(Core.shared.app, at, 16 * 6)];
}

- (BOOL)shifting { return _shifting || _followUntil; }
- (BOOL)joined { return !_steady || self.shifting || self.typing; }

- (BOOL)typing {
    for (int i = 0; i < FieldCount; i++) if (_shown[i]) return YES;
    return NO;
}

- (BOOL)refresh {
    if (_asleep || !_metal || !_size.width) return NO;
    if (_sending) { _link.paused = NO; return YES; }
    return [self send:Tick a:fixed(_size.width) b:fixed(_size.height)];
}

- (void)tick:(CADisplayLink *)link {
    _steady = YES;
    [self step:link];
    _steady = NO;
}

- (void)step:(CADisplayLink *)link {
    if (_followUntil) {
        if (link.timestamp > _followUntil) _followUntil = 0;
        [self fit];
    }
    if (_speed) {
        // The page runs on after the finger, and slows down as other pages on iOS do.
        CGFloat ms = MIN(MAX((link.targetTimestamp - link.timestamp) * 1000, 1), 34);
        CGFloat way = _speed * ms;
        _speed *= pow(0.998, ms);
        if (fabs(_speed) < 0.012) _speed = 0;
        float before = muster_moved(Core.shared.app, _list);
        [self send:Scroll a:0 b:fixed(way)];
        // At its end there is nowhere to run on to.
        if (fabs(way) > 0.5 && muster_moved(Core.shared.app, _list) == before) _speed = 0;
        if (!_speed) [self leave];
        return;
    }
    [self send:_retry ? Resize : Tick a:fixed(_size.width) b:fixed(_size.height)];
}

- (BOOL)send:(uint32_t)kind a:(int32_t)a b:(int32_t)b {
    if (_asleep || !_metal || _sending) return NO;
    _sending = YES;
    drawing = self;
    uint32_t wants = muster_event(Core.shared.app, kind, 0, a, b, (uint64_t)(CACurrentMediaTime() * 1e9));
    drawing = nil;
    _sending = NO;
    if ([Core.shared recover]) { [self setNeedsLayout]; return NO; }
    [self settle];
    _wants = wants;
    if (wants & (WantsJobs | WantsTend)) [Core.shared tend];
    _link.paused = !(_retry || _speed || _followUntil || wants & WantsFrame);
    return YES;
}

- (void)changed:(uint64_t)count {
    _untold = YES;
    if (count != _count && UIAccessibilityIsVoiceOverRunning()) UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, nil);
    _count = count;
}

- (NSArray *)accessibilityElements {
    if (!_untold || _sending) return _elements;
    _untold = NO;
    NSMutableData *room = [NSMutableData dataWithLength:32 << 10];
    uint64_t n = muster_read(Core.shared.app, room.mutableBytes, room.length);
    if (n > room.length) {
        room.length = n;
        n = muster_read(Core.shared.app, room.mutableBytes, room.length);
    }
    room.length = MIN(n, room.length);
    NSArray *sights = n ? [NSJSONSerialization JSONObjectWithData:room options:0 error:NULL] : nil;
    NSMutableArray *list = [NSMutableArray array];
    NSMutableDictionary *next = [NSMutableDictionary dictionary];
    for (NSDictionary *sight in sights) {
        int field = [sight[@"field"] intValue];
        if (field >= 0) {
            // The real field is read where the page has a place for it.
            if (field < FieldCount && _shown[field] && _fields[field]) [list addObject:_fields[field]];
            continue;
        }
        NSString *key = sight[@"node"];
        Node *e = _nodes[key] ?: [[Node alloc] initWithAccessibilityContainer:self];
        UIAccessibilityTraits traits = [sight[@"button"] boolValue] ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
        if ([sight[@"off"] boolValue]) traits |= UIAccessibilityTraitNotEnabled;
        if ([sight[@"on"] boolValue]) traits |= UIAccessibilityTraitSelected;
        e.node = strtoull(key.UTF8String, NULL, 10);
        e.accessibilityLabel = sight[@"label"];
        e.accessibilityTraits = traits;
        e.accessibilityFrameInContainerSpace = CGRectMake([sight[@"x"] doubleValue], [sight[@"y"] doubleValue], [sight[@"w"] doubleValue], [sight[@"h"] doubleValue]);
        next[key] = e;
        [list addObject:e];
    }
    _nodes = next;
    _elements = list;
    return list;
}

- (void)pressNode:(uint64_t)node { [self send:UI_EV_A11Y_ACTION act:UI_A11Y_ACT_PRESS node:node]; }

- (void)send:(uint32_t)kind act:(uint32_t)act node:(uint64_t)node {
    if (_asleep || !_metal || _sending) return;
    _sending = YES;
    drawing = self;
    _wants = muster_event(Core.shared.app, kind, act, (int32_t)node, (int32_t)(node >> 32), (uint64_t)(CACurrentMediaTime() * 1e9));
    drawing = nil;
    _sending = NO;
    if ([Core.shared recover]) { [self setNeedsLayout]; return; }
    [self refresh];
}

- (BOOL)accessibilityScroll:(UIAccessibilityScrollDirection)way {
    if (way != UIAccessibilityScrollDirectionDown && way != UIAccessibilityScrollDirectionUp) return NO;
    // With two pages, the one that is being read moves.
    CGPoint at = CGPointMake(_size.width / 2, _size.height / 2);
    id read = UIAccessibilityFocusedElement(UIAccessibilityNotificationVoiceOverIdentifier);
    if ([read isKindOfClass:Node.class] && [_elements containsObject:read]) {
        CGRect r = [read accessibilityFrameInContainerSpace];
        at = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
    }
    [self point:Move at:at];
    [self send:Scroll a:0 b:fixed(_size.height * 0.6 * (way == UIAccessibilityScrollDirectionDown ? 1 : -1))];
    UIAccessibilityPostNotification(UIAccessibilityPageScrolledNotification, nil);
    return YES;
}

- (BOOL)accessibilityPerformEscape {
    // It also closes what lies over the page.
    [self goBack];
    return YES;
}

// ---- fingers ----

- (void)point:(uint32_t)kind at:(CGPoint)p { [self send:kind a:fixed(p.x) b:fixed(p.y)]; }

- (void)goBack {
    muster_back(Core.shared.app);
    [self refresh];
}

- (void)press:(CGPoint)at {
    _origin = _last = at;
    _at = 0;
    _dragging = _sideways = NO;
    // A touch on a list that runs stops it, and presses nothing. One beside it is a press as ever.
    _caught = fabs(_speed) > 0.05 && muster_list(Core.shared.app, at.x, at.y) == _list;
    _speed = 0;
    if (!_caught) [self point:Down at:at];
}

- (void)drag:(CGPoint)at time:(NSTimeInterval)time {
    CGFloat dx = at.x - _origin.x, dy = at.y - _origin.y;
    if (!_dragging && !_sideways && hypot(dx, dy) > 8) {
        _sideways = _back >= 0 && _origin.x > _back - 8 && _origin.x < _back + 32 && dx > fabs(dy);
        _dragging = !_sideways;
        [self point:UI_EV_BLUR at:_origin];
        if (_dragging) {
            muster_hold(Core.shared.app);
            [self point:Move at:_origin];
            _list = muster_list(Core.shared.app, _origin.x, _origin.y);
            // Pulling the page down puts the keyboard away.
            if (dy > 0 && _origin.y < CGRectGetMinY(self.keyboardLayoutGuide.layoutFrame) - 120) [self endEditing:YES];
        }
        _last = at;
        _at = time;
        return;
    }
    if (!_dragging) return;
    CGFloat way = at.y - _last.y;
    NSTimeInterval ms = (time - _at) * 1000;
    if (_at && ms > 0) _speed = _speed * 0.35 + way / ms * 0.65;
    _last = at;
    _at = time;
    CGFloat speed = _speed;
    _steady = YES;
    [self send:Scroll a:0 b:fixed(way)];
    _steady = NO;
    _speed = speed;
    _link.paused = NO;
}

- (void)lift:(CGPoint)at time:(NSTimeInterval)time {
    if (_sideways) {
        if (at.x - _origin.x > 70) [self goBack];
    } else if (!_dragging) {
        if (!_caught) [self point:Up at:at];
        else _speed = 0;
        [self leave];
    } else {
        // A finger that rested before it left throws nothing.
        if (time - _at > 0.08 || fabs(_speed) < 0.08) _speed = 0;
        _speed = MIN(MAX(_speed, -9), 9);
        _dragging = NO;
        if (!_speed) [self leave];
        _link.paused = NO;
        return;
    }
    _dragging = _sideways = NO;
}

/// A finger that is gone rests nowhere, as a mouse would, so nothing under it stays darker.
- (void)leave { [self point:Move at:CGPointMake(-1, -1)]; }

- (void)let {
    _finger = nil;
    _dragging = _sideways = NO;
    _speed = 0;
    [self point:UI_EV_BLUR at:_origin];
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_finger) return;
    _finger = touches.anyObject;
    [self press:[_finger locationInView:self]];
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_finger && [touches containsObject:_finger]) [self drag:[_finger locationInView:self] time:_finger.timestamp];
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!_finger || ![touches containsObject:_finger]) return;
    [self lift:[_finger locationInView:self] time:_finger.timestamp];
    _finger = nil;
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [self let]; }

// ---- typing ----

- (UIView *)field:(int)i {
    if (_fields[i]) return _fields[i];
    UIView *field;
    if (i == Composer) {
        UITextView *text = [UITextView new];
        text.backgroundColor = UIColor.clearColor;
        text.textContainerInset = UIEdgeInsetsZero;
        text.textContainer.lineFragmentPadding = 0;
        text.delegate = self;
        text.accessibilityLabel = @"Message";
        field = text;
    } else {
        UITextField *line = [UITextField new];
        NSString *labels[ActionName0] = {@"", @"Server", @"Access key", @"Search", @"Name", @"Channel name", @"Label", @"What the agent should do", @"Code from the page",
            @"Project name", @"Folder on the server", @"Project name", @"Mark, an emoji or two letters", @"Branch to start from", @"Command to run in every new copy",
            @"Full name", @"Short name", @"Server name", @"Thread title", @"Find an archived thread"};
        line.accessibilityLabel = i < ActionName0 ? labels[i] : [NSString stringWithFormat:isActionName(i) ? @"Command %d, name" : @"Command %d, what it runs", (i - ActionName0) / 2 + 1];
        line.delegate = self;
        [line addTarget:self action:@selector(edited:) forControlEvents:UIControlEventEditingChanged];
        BOOL leads = i == Address || i == PersonName || isActionName(i);
        line.returnKeyType = leads ? UIReturnKeyNext : i == Key || i == FolderPath ? UIReturnKeyGo : i == Find || i == FindArchive ? UIReturnKeySearch : UIReturnKeyDone;
        if (i == Address) line.keyboardType = UIKeyboardTypeURL;
        if (i == Key) line.secureTextEntry = YES, line.textContentType = UITextContentTypePassword;
        // What a computer reads is typed as it is, and somebody's name is no word to correct.
        BOOL plain = i == Address || i == Key || i == ChannelName || i == LabelText || i == LoginCode || i == FolderPath || i == Base || i == Setup || i == PersonHandle || isActionCommand(i);
        if (plain) {
            line.autocapitalizationType = UITextAutocapitalizationTypeNone;
            line.autocorrectionType = UITextAutocorrectionTypeNo;
            line.spellCheckingType = UITextSpellCheckingTypeNo;
            line.smartQuotesType = UITextSmartQuotesTypeNo;
            line.smartDashesType = UITextSmartDashesTypeNo;
        }
        if (i == FolderPath) {
            // The end of a long path says where it is.
            NSMutableDictionary *how = [line.defaultTextAttributes mutableCopy];
            NSMutableParagraphStyle *cut = [how[NSParagraphStyleAttributeName] mutableCopy] ?: [NSMutableParagraphStyle new];
            cut.lineBreakMode = NSLineBreakByTruncatingHead;
            how[NSParagraphStyleAttributeName] = cut;
            line.defaultTextAttributes = how;
        }
        if (i == PersonName) line.autocapitalizationType = UITextAutocapitalizationTypeWords;
        if (i == Find || i == FindArchive || i == PersonName || i == ProjectMark) line.autocorrectionType = UITextAutocorrectionTypeNo;
        field = line;
    }
    field.tag = i;
    field.tintColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        return traits.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithRed:0x4F / 255.0 green:0xD0 / 255.0 blue:0xD9 / 255.0 alpha:1]
                                                                      : [UIColor colorWithRed:0 green:0x78 / 255.0 blue:0x8C / 255.0 alpha:1];
    }];
    UIView *window = [UIView new];
    window.clipsToBounds = YES;
    window.hidden = YES;
    [window addSubview:field];
    [self addSubview:window];
    _windows[i] = window;
    _fields[i] = field;
    return field;
}

- (void)take:(NSDictionary *)wants {
    _back = [wants[@"back"] doubleValue];
    BOOL shown[FieldCount] = {NO};
    [CATransaction begin];
    CATransaction.disableActions = YES;
    [UIView performWithoutAnimation:^{ for (NSDictionary *f in wants[@"fields"]) [self place:f]; }];
    for (NSDictionary *f in wants[@"fields"]) shown[[f[@"field"] intValue]] = YES;
    // Fields, glass and the keyboard are drawn by iOS and have to go along.
    NSString *look = wants[@"look"];
    UIUserInterfaceStyle style = [look isEqual:@"light"] ? UIUserInterfaceStyleLight : [look isEqual:@"dark"] ? UIUserInterfaceStyleDark : UIUserInterfaceStyleUnspecified;
    if (self.window && self.window.overrideUserInterfaceStyle != style) self.window.overrideUserInterfaceStyle = style;
    int keys = [wants[@"keys"] intValue];
    if (keys >= 0 && keys < FieldCount && shown[keys]) [_fields[keys] becomeFirstResponder];
    for (int i = 0; i < FieldCount; i++) {
        if (_shown[i] != shown[i]) _untold = YES;
        _shown[i] = shown[i];
        if (shown[i]) continue;
        if (_fields[i].isFirstResponder) [_fields[i] resignFirstResponder];
        _windows[i].hidden = YES;
    }
    if (keys == -1) [self endEditing:YES];
    [CATransaction commit];
    if ([wants[@"scan"] boolValue]) [Scan over:self.window.rootViewController found:^(NSString *link) { [Core.shared scanned:link]; }];
    if ([wants[@"buzz"] boolValue]) [[UIImpactFeedbackGenerator new] impactOccurred];
}

- (void)place:(NSDictionary *)f {
    int i = [f[@"field"] intValue];
    if (i < 0 || i >= FieldCount) return;
    UIView *field = [self field:i];
    CGFloat x = [f[@"x"] doubleValue], y = [f[@"y"] doubleValue], w = [f[@"w"] doubleValue], h = [f[@"h"] doubleValue];
    CGFloat top = MAX(y, [f[@"from"] doubleValue]), end = MIN(y + h, [f[@"to"] doubleValue]);
    CGRect window = CGRectMake(x, top, w, MAX(0, end - top)), inside = CGRectMake(0, y - top, w, h);
    if (!CGRectEqualToRect(_windows[i].frame, window)) _windows[i].frame = window;
    BOOL wider = field.frame.size.width != w;
    if (!CGRectEqualToRect(field.frame, inside)) field.frame = inside;
    // Hiding a field would take the keyboard from it, so one that is written in is only cut off.
    _windows[i].hidden = window.size.height < 1 && !field.isFirstResponder;
    CGFloat size = [f[@"size"] doubleValue];
    NSString *text = [f[@"text"] isKindOfClass:NSString.class] ? f[@"text"] : nil;
    if (i == Composer) {
        UITextView *view = (UITextView *)field;
        if (view.font.pointSize != size) {
            NSMutableParagraphStyle *lines = [NSMutableParagraphStyle new];
            lines.minimumLineHeight = lines.maximumLineHeight = round(size * 24 / 17);
            view.font = [UIFont systemFontOfSize:size];
            view.typingAttributes = @{NSFontAttributeName: view.font, NSParagraphStyleAttributeName: lines, NSForegroundColorAttributeName: UIColor.labelColor};
            if (!text && view.text.length) text = view.text;
        }
        if (text) {
            NSDictionary *look = view.typingAttributes;
            view.attributedText = [[NSAttributedString alloc] initWithString:text attributes:look];
            view.typingAttributes = look;
            // Text that was put here has a height too, and nobody typed it.
            if (text.length) wider = YES;
        }
        // In another width it has another height.
        if (wider && view.text.length) dispatch_async(dispatch_get_main_queue(), ^{ [self textViewDidChange:view]; });
        BOOL scrolls = [self tall:view] > h + 1;
        if (view.scrollEnabled != scrolls) view.scrollEnabled = scrolls;
    } else {
        UITextField *line = (UITextField *)field;
        if (line.font.pointSize != size) line.font = [UIFont systemFontOfSize:size];
        if (text) line.text = text;
    }
}

// Gives the slot for slanted words, SLANT in prose.blood, the system's own face. Without one they are upright.
- (void)slant {
    for (NSString *name in @[@".AppleSystemUIFontItalic", @"HelveticaNeue-Italic"]) {
        const char *spec = name.UTF8String;
        if (ui_metal_register_face(_metal, 16, (const uint8_t *)spec, strlen(spec), 0)) return;
    }
}

- (CGFloat)tall:(UITextView *)view { return ceil([view sizeThatFits:CGSizeMake(view.bounds.size.width, CGFLOAT_MAX)].height); }

- (void)write:(NSString *)text to:(NSInteger)field tall:(CGFloat)tall {
    NSData *data = [text ?: @"" dataUsingEncoding:NSUTF8StringEncoding];
    muster_typed(Core.shared.app, (uint32_t)field, data.bytes, data.length, fixed(tall));
    [self refresh];
}

- (void)textViewDidChange:(UITextView *)view { [self write:view.text to:view.tag tall:[self tall:view]]; }
- (void)edited:(UITextField *)line { [self write:line.text to:line.tag tall:0]; }

- (void)focus:(NSInteger)field on:(BOOL)on {
    muster_focus(Core.shared.app, (uint32_t)field, on);
    // This can come from inside -take:, so the picture follows with the next frame.
    if (!_asleep) _link.paused = NO;
}
- (void)textViewDidBeginEditing:(UITextView *)view { [self focus:view.tag on:YES]; }
- (void)textViewDidEndEditing:(UITextView *)view { [self focus:view.tag on:NO]; }
- (void)textFieldDidBeginEditing:(UITextField *)line { [self focus:line.tag on:YES]; }
- (void)textFieldDidEndEditing:(UITextField *)line { [self focus:line.tag on:NO]; }

- (void)submit:(NSInteger)field {
    muster_submit(Core.shared.app, (uint32_t)field);
    [self refresh];
}
- (BOOL)textFieldShouldReturn:(UITextField *)line { [self submit:line.tag]; return NO; }

// A keyboard with keys sends with Command and Return, and goes back with Escape.
- (NSArray<UIKeyCommand *> *)keyCommands {
    return @[[UIKeyCommand keyCommandWithInput:@"\r" modifierFlags:UIKeyModifierCommand action:@selector(sendKey)],
             [UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(goBack)]];
}
- (BOOL)canBecomeFirstResponder { return YES; }
- (void)sendKey { [self submit:Composer]; }
@end

@implementation ScreenController
- (void)loadView {
    _screen = [Screen new];
    self.view = _screen;
}
@end

// ---- what Blood calls while it draws ----

float blood_ui_measure_text(uint64_t h, const uint8_t *p, uint64_t n, float pt, uint64_t weight, const uint8_t *family, uint64_t len) {
    return ui_metal_measure_text(drawing.metal, p, n, pt, (uint32_t)weight, family, len);
}

uint64_t blood_ui_font_metrics(uint64_t h, float size, uint64_t face, float *out, uint64_t room) {
    float m[4] = {0};
    if (!drawing.metal || !out || room < 4 || face > UINT32_MAX || !ui_metal_font_metrics(drawing.metal, size, (uint32_t)face, m)) return 0;
    memcpy(out, m, sizeof m);
    return 4;
}

uint64_t blood_ui_toggle_fullscreen(uint64_t h) { return 0; }

uint64_t blood_ui_present_frame(uint64_t h, const QuadInst *q, uint64_t nq, const TriInst *tri, uint64_t nt, const IconRun *icons, uint64_t ni,
                                const TextRun *runs, uint64_t nr, const uint8_t *bytes, uint64_t nb, const StrokeInst *lines, uint64_t nl,
                                const ImageInst *images, uint64_t nm, const ClipRect *clips, uint64_t nc, uint64_t flags, uint64_t sidebar) {
    Screen *s = drawing;
    if (!s.metal || (nq | nt | ni | nr | nl | nm | nc) > UINT32_MAX) return 0;
    // With glass or a text field on the page, both have to move in the same frame.
    uint64_t dropped = ui_metal_dropped_frames(s.metal);
    uint64_t us = ui_metal_render_frame(s.metal, q, (uint32_t)nq, tri, (uint32_t)nt, icons, (uint32_t)ni, runs, (uint32_t)nr, bytes, nb, lines, (uint32_t)nl,
                                        images, (uint32_t)nm, clips, (uint32_t)nc, 0,
                                        (s.joined ? UI_METAL_FRAME_SYNC : 0u) | (flags & UI_PRESENT_OFFSCREEN ? UI_METAL_FRAME_OFFSCREEN : 0u));
    s.retry = ui_metal_dropped_frames(s.metal) != dropped;
#if TARGET_OS_SIMULATOR
    // A picture there only appears once the Mac has drawn it, which is a frame after the glass has moved.
    if (s.shifting) usleep(5000);
#endif
    return us;
}

uint64_t blood_ui_a11y_update(uint64_t h, const UiA11yNode *nodes, uint64_t count, const uint64_t *removed, uint64_t removed_count,
                              const uint8_t *p, uint64_t n, uint64_t focus, uint64_t focus_changed) {
    [drawing changed:count];
    return 1;
}

uint64_t blood_ui_a11y_announce(uint64_t h, const uint8_t *p, uint64_t n, uint64_t polite) {
    NSString *text = n ? [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] : nil;
    if (!text) return 0;
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,
        [[NSAttributedString alloc] initWithString:text attributes:@{UIAccessibilitySpeechAttributeQueueAnnouncement: @(polite != 0)}]);
    return 1;
}
