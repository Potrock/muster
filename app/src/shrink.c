// Makes a picture ready to be sent: upright, no larger than it has to be, in the colours every screen has, and
// without anything that is not to be seen, like where it was taken. The Mac and the iPhone both use this.
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

/// Draws `image` anew. What was transparent becomes white when it has to be `solid`.
static CGImageRef drawn(CGImageRef image, bool solid) {
    size_t w = CGImageGetWidth(image), h = CGImageGetHeight(image);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef on = CGBitmapContextCreate(NULL, w, h, 8, 0, space, (uint32_t)(solid ? kCGImageAlphaNoneSkipLast : kCGImageAlphaPremultipliedLast) | (uint32_t)kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!on) return NULL;
    CGRect all = CGRectMake(0, 0, w, h);
    if (solid) {
        CGContextSetRGBFillColor(on, 1, 1, 1, 1);
        CGContextFillRect(on, all);
    }
    CGContextDrawImage(on, all, image);
    CGImageRef out = CGBitmapContextCreateImage(on);
    CGContextRelease(on);
    return out;
}

/// Writes `image` into `out` and returns its length, or 0 when it is longer than `most`.
static uint64_t written(CGImageRef image, CFStringRef type, double quality, uint8_t *out, size_t most) {
    CFMutableDataRef file = CFDataCreateMutable(NULL, 0);
    CGImageDestinationRef to = CGImageDestinationCreateWithData(file, type, 1, NULL);
    uint64_t n = 0;
    if (to) {
        CFNumberRef q = CFNumberCreate(NULL, kCFNumberDoubleType, &quality);
        CFDictionaryRef how = CFDictionaryCreate(NULL, (const void *[]){kCGImageDestinationLossyCompressionQuality}, (const void *[]){q}, 1, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
        CGImageDestinationAddImage(to, image, how);
        if (CGImageDestinationFinalize(to) && (size_t)CFDataGetLength(file) <= most) {
            n = (uint64_t)CFDataGetLength(file);
            memcpy(out, CFDataGetBytePtr(file), n);
        }
        CFRelease(how);
        CFRelease(q);
        CFRelease(to);
    }
    CFRelease(file);
    return n;
}

/// Reads the picture in `in`, which is the file itself or, `by_name`, its path, and writes one into `out` whose
/// longer side has at most `side` dots: a PNG where that keeps edges sharp and is small, and otherwise a JPEG.
/// Returns its length, or 0 when there is no picture or no room.
uint64_t muster_shrink(const uint8_t *in, size_t in_len, bool by_name, uint32_t side, uint8_t *out, size_t out_len) {
    if (!in_len || !out_len || !side) return 0;
    CGImageSourceRef from = NULL;
    if (by_name) {
        CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, in, (CFIndex)in_len, false);
        if (url) { from = CGImageSourceCreateWithURL(url, NULL); CFRelease(url); }
    } else {
        CFDataRef file = CFDataCreate(NULL, in, (CFIndex)in_len);
        if (file) { from = CGImageSourceCreateWithData(file, NULL); CFRelease(file); }
    }
    if (!from) return 0;
    // A photo is a photo in any size. Everything else is more likely a screenshot or a drawing.
    CFStringRef type = CGImageSourceGetType(from);
    bool photo = type && (CFEqual(type, CFSTR("public.jpeg")) || CFEqual(type, CFSTR("public.heic")) || CFEqual(type, CFSTR("public.heif")) || CFEqual(type, CFSTR("com.adobe.raw-image")));
    CFNumberRef most = CFNumberCreate(NULL, kCFNumberSInt32Type, &(int32_t){(int32_t)side});
    CFDictionaryRef how = CFDictionaryCreate(NULL,
        (const void *[]){kCGImageSourceCreateThumbnailFromImageAlways, kCGImageSourceCreateThumbnailWithTransform, kCGImageSourceThumbnailMaxPixelSize},
        (const void *[]){kCFBooleanTrue, kCFBooleanTrue, most}, 3, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CGImageRef small = CGImageSourceGetCount(from) ? CGImageSourceCreateThumbnailAtIndex(from, CGImageSourceGetPrimaryImageIndex(from), how) : NULL;
    CFRelease(how);
    CFRelease(most);
    CFRelease(from);
    if (!small) return 0;
    uint64_t n = 0;
    if (!photo) {
        CGImageAlphaInfo alpha = CGImageGetAlphaInfo(small);
        CGImageRef sharp = drawn(small, alpha == kCGImageAlphaNone || alpha == kCGImageAlphaNoneSkipFirst || alpha == kCGImageAlphaNoneSkipLast);
        if (sharp) { n = written(sharp, CFSTR("public.png"), 1, out, out_len / 2); CGImageRelease(sharp); }
    }
    if (!n) {
        CGImageRef solid = drawn(small, true);
        for (double quality = 0.85; solid && !n && quality > 0.2; quality -= 0.2) n = written(solid, CFSTR("public.jpeg"), quality, out, out_len);
        if (solid) CGImageRelease(solid);
    }
    CGImageRelease(small);
    return n;
}
