// The keychain, which holds the server's address and the session.
#import <Foundation/Foundation.h>

@interface Keep : NSObject
/// `locked` is set when the phone has not been unlocked since it started, so nobody can tell yet.
+ (NSData *)read:(BOOL *)locked;
/// Nothing is kept when `session` is empty.
+ (void)write:(NSString *)session;
@end
