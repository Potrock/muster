// Starts the app, says when somebody looks at it, and lets iOS wake it for news.
#import "Core.h"
#import "Screen.h"
#import <BackgroundTasks/BackgroundTasks.h>
#import <UserNotifications/UserNotifications.h>

static NSString *const News = @"app.muster.news";

@interface App : UIResponder <UIApplicationDelegate, UNUserNotificationCenterDelegate>
@end

@implementation App
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    UNUserNotificationCenter.currentNotificationCenter.delegate = self;
    [BGTaskScheduler.sharedScheduler registerForTaskWithIdentifier:News usingQueue:dispatch_get_main_queue() launchHandler:^(BGTask *task) {
        [App plan];
        __block BOOL over = NO;
        void (^finish)(BOOL) = ^(BOOL ok) {
            if (over) return;
            over = YES;
            [task setTaskCompletedWithSuccess:ok];
        };
        task.expirationHandler = ^{ dispatch_async(dispatch_get_main_queue(), ^{ finish(NO); }); };
        [Core.shared look:^{ finish(YES); }];
    }];
    [Core.shared start];
    return YES;
}

/// iOS decides when it really happens: often after a while, and never for an app that was swiped away.
+ (void)plan {
    BGAppRefreshTaskRequest *request = [[BGAppRefreshTaskRequest alloc] initWithIdentifier:News];
    request.earliestBeginDate = [NSDate dateWithTimeIntervalSinceNow:10 * 60];
    [BGTaskScheduler.sharedScheduler submitTaskRequest:request error:NULL];
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center didReceiveNotificationResponse:(UNNotificationResponse *)response withCompletionHandler:(void (^)(void))done {
    [Core.shared respond:response done:done];
}

- (void)application:(UIApplication *)application didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)token { [Core.shared foundBy:token]; }

/// Usually an app that was signed without push, as a free Apple account does. It goes on looking for news by itself.
- (void)application:(UIApplication *)application didFailToRegisterForRemoteNotificationsWithError:(NSError *)error { NSLog(@"Muster: no notifications from the server: %@", error.localizedDescription); }
@end

@interface Scene : UIResponder <UIWindowSceneDelegate>
@property(nonatomic) UIWindow *window;
@end

@implementation Scene {
    UIBackgroundTaskIdentifier _grace;
}
- (Screen *)screen { return ((ScreenController *)_window.rootViewController).screen; }

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    _grace = UIBackgroundTaskInvalid;
    _window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    _window.rootViewController = [ScreenController new];
    [_window.rootViewController loadViewIfNeeded];
    Core.shared.screen = self.screen;
    [_window makeKeyAndVisible];
    [self scene:scene openURLContexts:options.URLContexts];
}

/// The iPhone's camera, or anything else, opened a link to Muster.
- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)contexts {
    for (UIOpenURLContext *c in contexts) if ([c.URL.scheme isEqualToString:@"muster"]) [Core.shared follow:c.URL.absoluteString];
}

- (void)sceneWillEnterForeground:(UIScene *)scene {
    [self endGrace];
    self.screen.asleep = NO;
    [Core.shared setActive:YES];
    [UNUserNotificationCenter.currentNotificationCenter removeAllDeliveredNotifications];
}

- (void)sceneDidEnterBackground:(UIScene *)scene {
    self.screen.asleep = YES;
    [Core.shared setActive:NO];
    [App plan];
    // What was just sent still has to leave, and an agent about to finish can still say so.
    _grace = [UIApplication.sharedApplication beginBackgroundTaskWithExpirationHandler:^{ [self endGrace]; }];
    [self lookAgain:_grace];
}

- (void)lookAgain:(UIBackgroundTaskIdentifier)grace {
    if (grace == UIBackgroundTaskInvalid || grace != _grace) return;
    if (UIApplication.sharedApplication.backgroundTimeRemaining < 6) { [self endGrace]; return; }
    [Core.shared look:^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self lookAgain:grace]; });
    }];
}

- (void)endGrace {
    if (_grace == UIBackgroundTaskInvalid) return;
    [UIApplication.sharedApplication endBackgroundTask:_grace];
    _grace = UIBackgroundTaskInvalid;
}
@end

int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"App"); } }
