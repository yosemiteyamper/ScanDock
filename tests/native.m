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

#import "SDHistory.h"
static void testHistory(void) {
    NSString *base = [NSTemporaryDirectory() stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]];
    SDHistory *db = [[SDHistory alloc] initWithPath:base];
    NSDictionary *a = @{@"value":@"00042", @"format":@"Code 39"};
    NSDictionary *b = @{@"value":@"a,\"b\nc", @"format":@"QR Code"};
    assert([db accept:a at:0 cooldown:0.5 duplicate:3]);
    assert(![db accept:b at:0.2 cooldown:0.5 duplicate:3]);
    assert([db accept:b at:1 cooldown:0.5 duplicate:3]);
    assert(![db accept:a at:2 cooldown:0.5 duplicate:3]);
    assert([db accept:a at:3 cooldown:0.5 duplicate:3]);
    assert(db.count == 3);
    [db newSession];
    assert(db.count == 0);
    db = [[SDHistory alloc] initWithPath:base];
    assert([db recent:100].count == 3 && [[db recent:1][0][@"value"] isEqual:@"00042"]);
    NSString *csv = [base stringByAppendingString:@".csv"];
    assert([db exportCSV:csv]);
    NSString *data = [NSString stringWithContentsOfFile:csv encoding:NSUTF8StringEncoding error:NULL];
    assert([data containsString:@"\"a,\"\"b\nc\""] && [data containsString:@"\"00042\""]);
    db = nil;
    [[NSFileManager defaultManager] removeItemAtPath:csv error:NULL];
    [[NSFileManager defaultManager] removeItemAtPath:base error:NULL];
    puts("History, cooldown, session reset and CSV passed");
}

#import "SDProtocol.h"
static int exchange(void) {
    SDProtocol *p = [[SDProtocol alloc] initWithKey:@"0123456789abcdef0123456789abcdef"
                                       identifier:@"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"];
    assert(![p encode:nil]);
    char line[1024];
    for (int i=0;i<4;i++) {
        if (!fgets(line,sizeof(line),stdin)) return 3;
        line[strcspn(line,"\n")] = 0;
        NSString *reply = [p receive:[NSString stringWithUTF8String:line]];
        if (!reply) return 4;
        if (i==1) reply = [p encode:@{@"id":[[NSUUID UUID] UUIDString], @"format":@"QR Code",
                                      @"value":@"00042 café 🚚", @"suffix":@"tab"}];
        if (i==2) { assert([p.result isEqual:@"stored"]); reply = [p encode:nil]; }
        fputs(reply.UTF8String, stdout);
        fflush(stdout);
    }
    return p.ready && p.pending == 0 ? 0 : 5;
}

#import "SDLink.h"
@interface SDLink (Host)
- (id)initWithKey:(NSString *)key identifier:(NSString *)identifier;
@end

// Only the fixture bypasses persistent credential storage. Never write the Mac Keychain.
@interface MemoryLink : SDLink
@end
@implementation MemoryLink
- (BOOL)saveKey:(NSString *)key {
    if (!SDHex(key)) return NO;
    [self setValue:key forKey:@"key"];
    return YES;
}
@end

#import "SDTrigger.h"
#import "SDPair.h"
static void testTrigger(void) {
    SDTrigger gate = {0};
    assert(!SDArmed(&gate,0,1.0));
    assert(SDPress(&gate,1.0,1));
    unsigned first = gate.ticket;
    assert(SDArmed(&gate,first,1.1));
    SDDisarm(&gate); // A saved scan consumes the window, including queued results.
    assert(!SDArmed(&gate,first,1.11));
    assert(!SDPress(&gate,1.3,1) && !SDPress(&gate,1.7,1));
    assert(SDPress(&gate,2.4,1));
    assert(!SDArmed(&gate,first,2.5));
    assert(!SDPress(&gate,3.8,1));
    assert(!SDArmed(&gate,gate.ticket,7.4));
    assert(SDPress(&gate,7.5,0));
    SDDisarm(&gate);
    SDPair *pair = [SDPair new];
    assert(![pair confirm]);
    NSString *bad = [@"" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
    assert([pair receive:[@"PAIR1 " stringByAppendingString:bad]]);
    assert(![pair receive:[@"OPEN " stringByAppendingString:bad]]);
    assert(!pair.code && !pair.savedKey);
    puts("Trigger, stale frames, debounce, expiry and comparison rejection passed");
}

static int testLink(BOOL pairing) {
    SDLink *link = [[MemoryLink alloc] initWithKey:@"0123456789abcdef0123456789abcdef"
                                   identifier:@"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"];
    [[NSUserDefaults standardUserDefaults] registerDefaults:@{@"suffix":@"enter", @"host":@""}];
    if (pairing) [link startPairing]; else [link start];
    BOOL sent = NO, acknowledged = NO;
    int count = 0;
    NSDate *timeout = [NSDate dateWithTimeIntervalSinceNow:14];
    while (timeout.timeIntervalSinceNow > 0) {
        @autoreleasepool {
            [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.03]];
            if (pairing && link.pairCode) {
                printf("%s\n", link.pairCode.UTF8String);
                fflush(stdout);
                [link confirmPairing];
            }
            if (!link.ready) { sent = NO; acknowledged = NO; continue; }
            if (!sent) {
                sent = YES;
                [link send:@{@"value":@"00042", @"format":@"Code 39", @"id":[[NSUUID UUID] UUIDString]}];
            }
            if (!acknowledged && [link.status hasSuffix:@"Receiver history"]) {
                acknowledged = YES;
                if (++count < (pairing ? 1 : 2)) continue;
                [link stop];
                return 0;
            }
        }
    }
    NSLog(@"Link timed out in %@",link.status);
    [link stop];
    return 7;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc>1 && !strcmp(argv[1],"--link")) return testLink(NO);
        if (argc>1 && !strcmp(argv[1],"--pair")) return testLink(YES);
        if (argc==2 && !strcmp(argv[1],"--exchange")) return exchange();
        testTrigger();
        testHistory();
        testImages([NSString stringWithUTF8String:argv[1]]);
    }
    return 0;
}
