// Stands in for iOS's HTTPS client (`ios/Muster/Wire.m`) where there is no iPhone: in tests and pictures,
// which have to link on a Mac. Nothing is ever sent, and every request goes unanswered.
#include <TargetConditionals.h>
#include <stddef.h>
#include <stdint.h>

#if !TARGET_OS_IPHONE
uint64_t muster_http_send(const uint8_t *method, size_t method_len, const uint8_t *url, size_t url_len, const uint8_t *headers, size_t headers_len,
                          const uint8_t *body, size_t body_len, uint64_t timeout_ms) {
    (void)method, (void)method_len, (void)url, (void)url_len, (void)headers, (void)headers_len, (void)body, (void)body_len, (void)timeout_ms;
    return 0;
}

uint64_t muster_http_size(void) { return 0; }

uint64_t muster_http_read(uint8_t *out, size_t out_len) { (void)out, (void)out_len; return 0; }
#endif
