#import "Core.h"
#import "BloodApp.h"
#import "Keep.h"
#import <UserNotifications/UserNotifications.h>

static NSString *const Marks = @"marks";

@implementation Core {
    NSCondition *_lock;
    NSMutableArray<NSNumber *> *_jobs;
    NSMutableArray<void (^)(void)> *_looks;
    BOOL _beating, _again, _restart, _started, _active, _dark, _asked;
    NSInteger _badge;
    CGFloat _top, _bottom, _keyboard, _scale;
    NSTimeInterval _fault;
    NSString *_marks;
}

+ (Core *)shared {
    static Core *core;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ core = [Core new]; });
    return core;
}

- (instancetype)init {
    if (!(self = [super init])) return nil;
    _lock = [NSCondition new];
    _jobs = [NSMutableArray array];
    _looks = [NSMutableArray array];
    _top = 59, _bottom = 34, _scale = 1;
    [self open];
    return self;
}

- (void)open {
    _marks = [NSUserDefaults.standardUserDefaults stringForKey:Marks] ?: @"";
    NSData *known = [_marks dataUsingEncoding:NSUTF8StringEncoding];
    _app = muster_open(known.bytes, known.length);
    [self fit];
}

- (void)fit {
    muster_fit(_app, (int32_t)lrint(_top * 16), (int32_t)lrint(_bottom * 16), (int32_t)lrint(_keyboard * 16), (uint32_t)lrint(_scale * 1000), _dark, _active);
}

- (void)fitTop:(CGFloat)top bottom:(CGFloat)bottom keyboard:(CGFloat)keyboard scale:(CGFloat)scale dark:(BOOL)dark {
    if (top == _top && bottom == _bottom && keyboard == _keyboard && scale == _scale && dark == _dark) return;
    _top = top, _bottom = bottom, _keyboard = keyboard, _scale = scale, _dark = dark;
    [self fit];
}

- (void)start {
    if (_started) return;
    BOOL locked = NO;
    NSData *saved = [Keep read:&locked];
    if (locked) {
        // Nobody has unlocked the phone since it started. Without the keychain this would look like signing out.
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(start) name:UIApplicationProtectedDataDidBecomeAvailable object:nil];
        return;
    }
    _started = YES;
    NSThread *thread = [[NSThread alloc] initWithBlock:^{ [self talk:saved]; }];
    thread.name = @"Muster server";
    thread.stackSize = 8 << 20;
    [thread start];
}

- (void)setActive:(BOOL)active {
    _active = active;
    [self fit];
    [_lock lock];
    _beating = active;
    _again = active;
    [_lock signal];
    [_lock unlock];
    if (![_screen refresh]) [self tend];
}

- (void)look:(void (^)(void))done {
    [_lock lock];
    [_looks addObject:done];
    [_lock signal];
    [_lock unlock];
    [self start];
    if (!_started) [self finishLooks];
}

- (void)finishLooks {
    [_lock lock];
    NSArray *looks = _looks.copy;
    [_looks removeAllObjects];
    [_lock unlock];
    for (void (^done)(void) in looks) done();
}

- (void)follow:(NSString *)link {
    NSData *to = [link dataUsingEncoding:NSUTF8StringEncoding];
    muster_follow(_app, to.bytes, to.length);
    if (![_screen refresh]) [self tend];
}

// ---- the server's thread ----

- (void)talk:(NSData *)saved {
    blood_thread_enter();
    uint64_t line = muster_line();
    [self tell:muster_resume(line, saved.bytes, saved.length) looked:YES];
    for (;;) @autoreleasepool {
        [_lock lock];
        NSDate *beat = [NSDate dateWithTimeIntervalSinceNow:1];
        while (!_jobs.count && !_looks.count && !_again) {
            if (!_beating) [_lock wait];
            else if (![_lock waitUntilDate:beat]) break;
        }
        uint64_t job = _jobs.firstObject.unsignedLongLongValue;
        if (_jobs.count) [_jobs removeObjectAtIndex:0];
        else _again = NO;
        BOOL restart = _restart;
        _restart = NO;
        [_lock unlock];
        uint64_t news = restart ? 0 : muster_work(line, job);
        if (!restart && blood_last_trap_code()) {
            NSLog(@"Muster: the line to the server failed: %s", blood_last_trap_msg());
            line = muster_line();
            restart = YES;
        }
        if (restart) {
            NSData *again = [Keep read:NULL];
            news = muster_resume(line, again.bytes, again.length);
        }
        [self tell:news looked:!job];
    }
}

- (void)tell:(uint64_t)news looked:(BOOL)looked {
    if (!news && !looked) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (news) {
            muster_hear(self->_app, news);
            if (![self.screen refresh]) [self tend];
        }
        if (looked) [self finishLooks];
    });
}

// ---- after an event ----

- (void)tend {
    uint64_t jobs = muster_jobs(_app);
    if (jobs) {
        [_lock lock];
        [_jobs addObject:@(jobs)];
        [_lock signal];
        [_lock unlock];
    }
    static NSMutableData *room;
    if (!room) room = [NSMutableData dataWithLength:64 << 10];
    uint64_t n = muster_wants(_app, room.mutableBytes, room.length);
    if (n > room.length) {
        room.length = n * 2;
        n = muster_wants(_app, room.mutableBytes, room.length);
    }
    if (!n || n > room.length) { [self recover]; return; }
    NSDictionary *wants = [NSJSONSerialization JSONObjectWithData:[NSData dataWithBytesNoCopy:room.mutableBytes length:n freeWhenDone:NO] options:0 error:NULL];
    if (![wants isKindOfClass:NSDictionary.class]) return;
    NSString *keep = wants[@"keep"];
    if ([keep isKindOfClass:NSString.class]) [Keep write:keep];
    NSString *copy = wants[@"copy"];
    if ([copy isKindOfClass:NSString.class]) UIPasteboard.generalPasteboard.string = copy;
    if (![_marks isEqual:wants[@"marks"]]) {
        _marks = wants[@"marks"];
        [NSUserDefaults.standardUserDefaults setObject:_marks forKey:Marks];
    }
    [self notify:wants];
    [_screen take:wants];
}

- (void)notify:(NSDictionary *)wants {
    UNUserNotificationCenter *center = UNUserNotificationCenter.currentNotificationCenter;
    // Asking makes sense once there is something to be told about.
    if ([wants[@"signed_in"] boolValue] && _active && !_asked) {
        _asked = YES;
        [center requestAuthorizationWithOptions:UNAuthorizationOptionAlert | UNAuthorizationOptionSound | UNAuthorizationOptionBadge completionHandler:^(BOOL ok, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{ self->_badge = -1; [self tend]; });
        }];
    }
    NSInteger badge = [wants[@"badge"] integerValue];
    if (badge != _badge) {
        _badge = badge;
        [center setBadgeCount:badge withCompletionHandler:nil];
    }
    for (NSDictionary *note in wants[@"notes"]) {
        UNMutableNotificationContent *content = [UNMutableNotificationContent new];
        content.title = note[@"title"];
        content.body = note[@"body"];
        content.sound = UNNotificationSound.defaultSound;
        content.threadIdentifier = note[@"link"];
        // The newest word about a thread takes the place of the one before.
        [center addNotificationRequest:[UNNotificationRequest requestWithIdentifier:note[@"link"] content:content trigger:nil] withCompletionHandler:nil];
    }
}

- (BOOL)recover {
    if (!blood_last_trap_code()) return NO;
    NSLog(@"Muster: %s", blood_last_trap_msg());
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    // The same fault right after starting over would only repeat.
    if (_fault && now - _fault < 10) abort();
    _fault = now;
    [self open];
    // The server's thread is unharmed. Its news fills the new state.
    [_lock lock];
    [_jobs removeAllObjects];
    _restart = YES;
    _again = YES;
    [_lock signal];
    [_lock unlock];
    return YES;
}
@end
