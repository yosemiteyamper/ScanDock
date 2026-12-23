#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import "SDDecoder.h"

static NSDictionary *decode(SDDecoder *decoder, NSString *file) {
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:file], NULL);
    if (!src) return nil;
    CGImageRef image = CGImageSourceCreateImageAtIndex(src, 0, NULL);
    CFRelease(src);
    if (!image) return nil;
    int w = (int)CGImageGetWidth(image), h = (int)CGImageGetHeight(image), stride = w + 16;
    NSMutableData *luma = [NSMutableData dataWithLength:stride*h];
    CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
    CGContextRef ctx = CGBitmapContextCreate(luma.mutableBytes, w, h, 8, stride, gray, (CGBitmapInfo)kCGImageAlphaNone);
    CGContextSetGrayFillColor(ctx, 1, 1);
    CGContextFillRect(ctx, CGRectMake(0,0,w,h));
    CGContextDrawImage(ctx, CGRectMake(0,0,w,h), image);
    CGContextRelease(ctx);
    CGColorSpaceRelease(gray);
    CGImageRelease(image);
    return [decoder decodeLuma:luma.bytes width:w height:h stride:stride];
}

static void testImages(NSString *root) {
    NSArray *dirs = @[@"ean13", @"ean8", @"upca", @"upce", @"code128", @"code39",
                      @"code93", @"itf", @"qrcode", @"datamatrix"];
    SDDecoder *reader = [[SDDecoder alloc] initWithFormats:SDFormats()];
    SDDecoder *off = [[SDDecoder alloc] initWithFormats:@[]];
    for (NSUInteger i = 0; i < dirs.count; i++) {
        NSString *dir = [root stringByAppendingFormat:@"/%@-1", dirs[i]];
        BOOL passed = NO;
        NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:NULL];
        for (NSString *name in [files sortedArrayUsingSelector:@selector(compare:)]) {
            if (![@[@"jpg", @"png"] containsObject:name.pathExtension]) continue;
            NSString *file = [dir stringByAppendingPathComponent:name];
            NSString *expected = [NSString stringWithContentsOfFile:[file.stringByDeletingPathExtension
                stringByAppendingPathExtension:@"txt"] encoding:NSUTF8StringEncoding error:NULL];
            NSDictionary *r = decode(reader, file);
            if ([r[@"value"] isEqual:expected] && [r[@"format"] isEqual:SDFormats()[i]]) {
                printf("Decoded %s/%s\n", [dirs[i] UTF8String], name.UTF8String);
                assert(!decode(off, file));
                passed = YES;
                break;
            }
        }
        if (!passed) { NSLog(@"No match for %@", dir); exit(1); }
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
        testImages([NSString stringWithUTF8String:argv[1]]);
    }
    return 0;
}
