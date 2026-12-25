#import "Pick.h"
#import "Core.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

// The same as CLIP_SIDE, THUMB_SIDE and CLIP_BYTES in clips.blood.
enum { Side = 2048, Thumb = 440, Most = 3000000 };

/// Makes a picture ready to be sent. It is in app/src/shrink.c, which the Mac uses too.
extern uint64_t muster_shrink(const uint8_t *in, size_t in_len, bool by_name, uint32_t side, uint8_t *out, size_t out_len);

static NSData *shrunk(NSData *from, BOOL byName, uint32_t side) {
    NSMutableData *out = [NSMutableData dataWithLength:Most];
    out.length = muster_shrink(from.bytes, from.length, byName, side, out.mutableBytes, out.length);
    return out;
}

/// Hands a picture to the app, or word that there was none.
static void deliver(NSData *from, BOOL byName) {
    NSData *file = from.length ? shrunk(from, byName, Side) : [NSData data];
    NSData *small = file.length ? shrunk(file, NO, Thumb) : [NSData data];
    dispatch_async(dispatch_get_main_queue(), ^{ [Core.shared attach:file small:small]; });
}

/// Fetches one after the other, so that they keep their order and only one at a time is in memory. One may
/// still have to come from iCloud.
static void fetch(NSArray<NSItemProvider *> *list, NSUInteger i) {
    if (i >= list.count) return;
    [list[i] loadFileRepresentationForTypeIdentifier:UTTypeImage.identifier completionHandler:^(NSURL *url, NSError *error) {
        // The file is gone when this returns.
        @autoreleasepool { deliver(url.path ? [NSData dataWithBytes:url.fileSystemRepresentation length:strlen(url.fileSystemRepresentation)] : nil, YES); }
        fetch(list, i + 1);
    }];
}

static void take(NSArray<NSItemProvider *> *all, NSInteger most) {
    NSMutableArray *list = [NSMutableArray array];
    for (NSItemProvider *p in all) if (list.count < (NSUInteger)MAX(0, most) && [p hasItemConformingToTypeIdentifier:UTTypeImage.identifier]) [list addObject:p];
    if (!list.count) return;
    [Core.shared coming:list.count];
    fetch(list, 0);
}

@interface Pick () <PHPickerViewControllerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@end

@implementation Pick {
    NSInteger _most;
}

+ (void)over:(UIViewController *)page at:(CGPoint)at most:(NSInteger)most {
    if (page.presentedViewController || most < 1) return;
    // iOS does not hold on to whom it tells.
    static Pick *pick;
    pick = [Pick new];
    pick->_most = most;
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) { [pick library:page]; return; }
    UIAlertController *ways = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [ways addAction:[UIAlertAction actionWithTitle:@"Photo Library" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [pick library:page]; }]];
    [ways addAction:[UIAlertAction actionWithTitle:@"Take Photo" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { [pick camera:page]; }]];
    [ways addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    ways.popoverPresentationController.sourceView = page.view;
    ways.popoverPresentationController.sourceRect = CGRectMake(at.x - 1, at.y - 1, 2, 2);
    [page presentViewController:ways animated:YES completion:nil];
}

/// iOS's own page for this. Muster only ever sees what is chosen there, so it needs no permission.
- (void)library:(UIViewController *)page {
    PHPickerConfiguration *how = [PHPickerConfiguration new];
    how.filter = PHPickerFilter.imagesFilter;
    how.selectionLimit = _most;
    how.selection = PHPickerConfigurationSelectionOrdered;
    how.preferredAssetRepresentationMode = PHPickerConfigurationAssetRepresentationModeCurrent;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:how];
    picker.delegate = self;
    [page presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    take([results valueForKey:@"itemProvider"], _most);
}

- (void)camera:(UIViewController *)page {
    UIImagePickerController *camera = [UIImagePickerController new];
    camera.sourceType = UIImagePickerControllerSourceTypeCamera;
    camera.delegate = self;
    [page presentViewController:camera animated:YES completion:nil];
}

- (void)imagePickerController:(UIImagePickerController *)camera didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey, id> *)info {
    [camera dismissViewControllerAnimated:YES completion:nil];
    UIImage *photo = info[UIImagePickerControllerOriginalImage];
    if (!photo) return;
    [Core.shared coming:1];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ @autoreleasepool { deliver(UIImageJPEGRepresentation(photo, 0.95), NO); } });
}

+ (BOOL)canPaste { return UIPasteboard.generalPasteboard.hasImages && !UIPasteboard.generalPasteboard.hasStrings; }
+ (void)paste:(NSInteger)most { take(UIPasteboard.generalPasteboard.itemProviders, most); }
@end
