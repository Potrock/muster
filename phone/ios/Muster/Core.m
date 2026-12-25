#import "Core.h"
#import "BloodApp.h"
#import "Glass.h"
#import "Keep.h"
#import <UserNotifications/UserNotifications.h>

static NSString *const Marks = @"marks";
/// The word that stands for this session in every notification from the server.
static NSString *const Stamp = @"stamp";
static NSString *const Permission = @"permission", *const Allow = @"allow", *const Decline = @"decline";

@implementation Core {
    NSCondition *_lock;
    NSMutableArray<NSNumber *> *_jobs;
    NSMutableArray<void (^)(void)> *_looks;
    BOOL _beating, _again, _restart, _started, _active, _asked;
    NSInteger _badge;
    Room _room;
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
    // An iPhone 18 Pro, until there is a screen.
    _room = (Room){{402 * 16, 874 * 16, 59 * 16, 34 * 16}, 1000, 0};
    [self open];
    return self;
}

- (void)open {
    _marks = [NSUserDefaults.standardUserDefaults stringForKey:Marks] ?: @"";
    NSData *known = [_marks dataUsingEncoding:NSUTF8StringEncoding];
    _app = muster_open(known.bytes, known.length);
    [self heed];
    [self fit];
}

- (void)heed { muster_heed(_app, Glass.wanted, UIAccessibilityIsReduceMotionEnabled(), UIAccessibilityDarkerSystemColorsEnabled()); }

- (void)fit { muster_fit(_app, _room.at, RoomBent + 1, _room.scale, _room.dark, _active); }

- (BOOL)fit:(Room)room {
    if (!memcmp(&room, &_room, sizeof room)) return NO;
    _room = room;
    [self fit];
    return YES;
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
    // Previews may have been turned on or off meanwhile.
    if (active && _asked) [self askApple];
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

- (void)scanned:(NSString *)link {
    NSData *to = [link dataUsingEncoding:NSUTF8StringEncoding];
    muster_scanned(_app, to.bytes, to.length);
    if (![_screen refresh]) [self tend];
}

- (void)coming:(NSInteger)count {
    muster_coming(_app, (int32_t)count);
    if (![_screen refresh]) [self tend];
}

- (void)attach:(NSData *)file small:(NSData *)small {
    muster_attach(_app, file.bytes, file.length, small.bytes, small.length);
    if (![_screen refresh]) [self tend];
}

// ---- notifications from the server ----

/// Asks iOS where Apple finds this phone, and readies the two answers a question can have. They need the
/// phone to be unlocked. Without previews nobody could see what they allow, so then there are none.
- (void)askApple {
    [UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
        BOOL shown = settings.showPreviewsSetting != UNShowPreviewsSettingNever;
        UNNotificationActionOptions unlocked = UNNotificationActionOptionAuthenticationRequired;
        NSArray *answers = shown ? @[[UNNotificationAction actionWithIdentifier:Allow title:@"Allow" options:unlocked], [UNNotificationAction actionWithIdentifier:Decline title:@"Decline" options:unlocked | UNNotificationActionOptionDestructive]] : @[];
        [UNUserNotificationCenter.currentNotificationCenter setNotificationCategories:[NSSet setWithObject:[UNNotificationCategory categoryWithIdentifier:Permission actions:answers intentIdentifiers:@[] options:0]]];
        dispatch_async(dispatch_get_main_queue(), ^{ if (self->_asked) [UIApplication.sharedApplication registerForRemoteNotifications]; });
    }];
}

/// Whether Apple reaches this app through its sandbox. That is what the app was signed for, which stands in the
/// profile Xcode puts inside. An app from TestFlight or the App Store has none.
static BOOL fromXcode(void) {
#if TARGET_OS_SIMULATOR
    return YES;
#else
    NSString *path = [NSBundle.mainBundle pathForResource:@"embedded" ofType:@"mobileprovision"];
    NSData *profile = path ? [NSData dataWithContentsOfFile:path] : nil;
    if (!profile) return NO;
    // The list is in there as plain text, with a signature around it.
    NSRange from = [profile rangeOfData:[@"<?xml" dataUsingEncoding:NSUTF8StringEncoding] options:0 range:NSMakeRange(0, profile.length)];
    NSRange to = [profile rangeOfData:[@"</plist>" dataUsingEncoding:NSUTF8StringEncoding] options:NSDataSearchBackwards range:NSMakeRange(0, profile.length)];
    if (from.location == NSNotFound || to.location == NSNotFound || to.location < from.location) return NO;
    NSDictionary *list = [NSPropertyListSerialization propertyListWithData:[profile subdataWithRange:NSMakeRange(from.location, NSMaxRange(to) - from.location)] options:0 format:nil error:nil];
    return [list isKindOfClass:NSDictionary.class] && [list[@"Entitlements"] isKindOfClass:NSDictionary.class] && [list[@"Entitlements"][@"aps-environment"] isEqual:@"development"];
#endif
}

- (void)foundBy:(NSData *)token {
    // Whoever signed out in the meantime wants nothing more.
    if (!_asked) return;
    NSMutableString *hex = [NSMutableString string];
    const uint8_t *bytes = token.bytes;
    for (NSUInteger i = 0; i < token.length; i++) [hex appendFormat:@"%02x", bytes[i]];
    NSUserDefaults *kept = NSUserDefaults.standardUserDefaults;
    if (![kept stringForKey:Stamp]) [kept setObject:NSUUID.UUID.UUIDString forKey:Stamp];
    NSData *to = [hex dataUsingEncoding:NSUTF8StringEncoding], *stamp = [[kept stringForKey:Stamp] dataUsingEncoding:NSUTF8StringEncoding];
    muster_device(_app, to.bytes, to.length, stamp.bytes, stamp.length, fromXcode());
    [self tend];
}

/// Nothing may arrive for somebody who signed out, even if the server never heard of it.
- (void)unregister {
    _asked = NO;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:Stamp];
    [UIApplication.sharedApplication unregisterForRemoteNotifications];
    [UNUserNotificationCenter.currentNotificationCenter removeAllDeliveredNotifications];
}

- (void)respond:(UNNotificationResponse *)response done:(void (^)(void))done {
    UNNotificationRequest *request = response.notification.request;
    NSDictionary *info = request.content.userInfo;
    NSString *link = [info[@"link"] isKindOfClass:NSString.class] ? info[@"link"] : request.identifier;
    // From the server, but for an earlier session, and perhaps from another server: the numbers mean nothing here.
    BOOL old = info[@"aps"] && ![info[@"stamp"] isEqual:[NSUserDefaults.standardUserDefaults stringForKey:Stamp]];
    BOOL allow = [response.actionIdentifier isEqual:Allow];
    if (!allow && ![response.actionIdentifier isEqual:Decline]) {
        if (!old && [response.actionIdentifier isEqual:UNNotificationDefaultActionIdentifier]) [self follow:link];
        done();
        return;
    }
    NSNumber *approval = info[@"approval"];
    if (old || ![approval isKindOfClass:NSNumber.class] || approval.longLongValue <= 0) {
        [self say:@"Your answer did not count" body:@"That question came before you signed in here. Open Muster to see what waits." link:@"muster"];
        done();
        return;
    }
    NSData *to = [link dataUsingEncoding:NSUTF8StringEncoding];
    muster_answer(_app, approval.longLongValue, allow, to.bytes, to.length);
    [self tend];
    // The first look may be the one the app starts with. The answer leaves before the second.
    [self look:^{ [self look:done]; }];
}

- (void)say:(NSString *)title body:(NSString *)body link:(NSString *)link {
    UNMutableNotificationContent *content = [UNMutableNotificationContent new];
    content.title = title;
    content.body = body;
    content.sound = UNNotificationSound.defaultSound;
    content.threadIdentifier = link;
    // The newest word about a thread takes the place of the one before.
    [UNUserNotificationCenter.currentNotificationCenter addNotificationRequest:[UNNotificationRequest requestWithIdentifier:link content:content trigger:nil] withCompletionHandler:nil];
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
    if ([keep isKindOfClass:NSString.class]) {
        [Keep write:keep];
        if (!keep.length) [self unregister];
    }
    NSString *copy = wants[@"copy"];
    if ([copy isKindOfClass:NSString.class]) UIPasteboard.generalPasteboard.string = copy;
    NSString *page = wants[@"open"];
    NSURL *link = [page isKindOfClass:NSString.class] ? [NSURL URLWithString:page] : nil;
    // Only a web page, so that no server can start another app with an address of its own.
    if ([@[@"https", @"http"] containsObject:link.scheme.lowercaseString ?: @""]) [UIApplication.sharedApplication openURL:link options:@{} completionHandler:nil];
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
            if (ok) [self askApple];
            dispatch_async(dispatch_get_main_queue(), ^{ self->_badge = -1; [self tend]; });
        }];
    }
    NSInteger badge = [wants[@"badge"] integerValue];
    if (badge != _badge) {
        _badge = badge;
        [center setBadgeCount:badge withCompletionHandler:nil];
    }
    for (NSDictionary *note in wants[@"notes"]) [self say:note[@"title"] body:note[@"body"] link:note[@"link"]];
}

- (BOOL)recover {
    if (!blood_last_trap_code()) return NO;
    NSLog(@"Muster: %s", blood_last_trap_msg());
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    // The same fault right after starting over would only repeat.
    if (_fault && now - _fault < 10) abort();
    _fault = now;
    [self open];
    if (_asked) [UIApplication.sharedApplication registerForRemoteNotifications];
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
