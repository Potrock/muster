// The three functions Blood asks for its HTTPS. They are only called on the server's thread, one request at a time.
#import <Foundation/Foundation.h>

@interface Redirects : NSObject <NSURLSessionTaskDelegate>
@end
@implementation Redirects
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response
        newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))done {
    // The session goes along with a request, so it may only go to the server it is for.
    NSURL *from = task.originalRequest.URL, *to = request.URL;
    BOOL same = [from.scheme isEqual:to.scheme] && [from.host isEqual:to.host] && (from.port == to.port || [from.port isEqual:to.port]);
    done(same ? request : nil);
}
@end

static NSData *answer;

static NSString *string(const uint8_t *p, size_t n) { return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] ?: @""; }

uint64_t muster_http_send(const uint8_t *method, size_t method_len, const uint8_t *url, size_t url_len, const uint8_t *headers, size_t headers_len,
                          const uint8_t *body, size_t body_len, uint64_t timeout_ms) {
    static NSURLSession *session;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.HTTPShouldSetCookies = NO;
        config.URLCache = nil;
        session = [NSURLSession sessionWithConfiguration:config delegate:[Redirects new] delegateQueue:nil];
    });
    @autoreleasepool {
        answer = nil;
        NSURL *to = [NSURL URLWithString:string(url, url_len)];
        if (!to.host) return 0;
        NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:to];
        request.HTTPMethod = string(method, method_len);
        // Everything else waits meanwhile, so a server that stays silent is given up on soon.
        request.timeoutInterval = timeout_ms ? MIN(timeout_ms / 1000.0, 15) : 15;
        if (body_len) request.HTTPBody = [NSData dataWithBytes:body length:body_len];
        for (NSString *line in [string(headers, headers_len) componentsSeparatedByString:@"\n"]) {
            NSRange colon = [line rangeOfString:@": "];
            if (colon.location != NSNotFound) [request setValue:[line substringFromIndex:NSMaxRange(colon)] forHTTPHeaderField:[line substringToIndex:colon.location]];
        }
        dispatch_semaphore_t done = dispatch_semaphore_create(0);
        __block NSData *data;
        __block NSInteger status = 0;
        [[session dataTaskWithRequest:request completionHandler:^(NSData *got, NSURLResponse *response, NSError *error) {
            if (error) NSLog(@"Muster: %@", error.localizedDescription);
            else if ([response isKindOfClass:NSHTTPURLResponse.class]) { data = got; status = ((NSHTTPURLResponse *)response).statusCode; }
            dispatch_semaphore_signal(done);
        }] resume];
        dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        answer = data;
        return (uint64_t)status;
    }
}

uint64_t muster_http_size(void) { return answer.length; }

uint64_t muster_http_read(uint8_t *out, size_t out_len) {
    size_t n = MIN(out_len, answer.length);
    if (n) memcpy(out, answer.bytes, n);
    answer = nil;
    return n;
}
