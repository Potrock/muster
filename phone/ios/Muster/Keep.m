#import "Keep.h"
#import <Security/Security.h>

@implementation Keep
+ (NSMutableDictionary *)query {
    return [@{(id)kSecClass: (id)kSecClassGenericPassword, (id)kSecAttrService: @"app.muster", (id)kSecAttrAccount: @"session"} mutableCopy];
}

+ (NSData *)read:(BOOL *)locked {
    NSMutableDictionary *query = self.query;
    query[(id)kSecReturnData] = @YES;
    CFTypeRef found = NULL;
    OSStatus status = SecItemCopyMatching((CFDictionaryRef)query, &found);
    if (locked) *locked = status == errSecInteractionNotAllowed;
    return status == errSecSuccess ? CFBridgingRelease(found) : nil;
}

+ (void)write:(NSString *)session {
    NSData *data = [session dataUsingEncoding:NSUTF8StringEncoding];
    if (data.length && [data isEqual:[self read:NULL]]) return;
    SecItemDelete((CFDictionaryRef)self.query);
    if (!data.length) return;
    NSMutableDictionary *item = self.query;
    item[(id)kSecValueData] = data;
    // Looking for news in the background needs it while the phone is locked. It never leaves this phone.
    item[(id)kSecAttrAccessible] = (id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
    OSStatus status = SecItemAdd((CFDictionaryRef)item, NULL);
    if (status != errSecSuccess) NSLog(@"Muster: the keychain did not take the session (%d)", (int)status);
}
@end
