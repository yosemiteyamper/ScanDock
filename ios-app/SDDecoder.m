#import "SDDecoder.h"
#import "ZXBinaryBitmap.h"
#import "ZXDecodeHints.h"
#import "ZXHybridBinarizer.h"
#import "ZXPlanarYUVLuminanceSource.h"
#import "ZXMultiFormatOneDReader.h"
#import "ZXDataMatrixReader.h"
#import "ZXQRCodeReader.h"
#import "ZXResult.h"

static const ZXBarcodeFormat types[] = {
    kBarcodeFormatEan13, kBarcodeFormatEan8, kBarcodeFormatUPCA, kBarcodeFormatUPCE,
    kBarcodeFormatCode128, kBarcodeFormatCode39, kBarcodeFormatCode93, kBarcodeFormatITF,
    kBarcodeFormatQRCode, kBarcodeFormatDataMatrix
};

NSArray *SDFormats(void) {
    return @[@"EAN-13", @"EAN-8", @"UPC-A", @"UPC-E", @"Code 128", @"Code 39",
             @"Code 93", @"ITF", @"QR Code", @"Data Matrix"];
}

@implementation SDDecoder {
    ZXDecodeHints *_hints;
    NSArray *_readers;
}

- (id)initWithFormats:(NSArray *)enabled {
    if ((self = [super init])) {
        _hints = [ZXDecodeHints hints];
        NSMutableArray *readers = [NSMutableArray array];
        NSArray *all = SDFormats();
        BOOL linear = NO;
        for (NSUInteger i = 0; i < all.count; i++) {
            if (![enabled containsObject:all[i]]) continue;
            [_hints addPossibleFormat:types[i]];
            if (i < 8) linear = YES;
        }
        if (linear) [readers addObject:[[ZXMultiFormatOneDReader alloc] initWithHints:_hints]];
        if ([_hints containsFormat:kBarcodeFormatQRCode]) [readers addObject:[ZXQRCodeReader new]];
        if ([_hints containsFormat:kBarcodeFormatDataMatrix]) [readers addObject:[ZXDataMatrixReader new]];
        _readers = readers;
    }
    return self;
}

- (NSDictionary *)decodeLuma:(const unsigned char *)base width:(int)width height:(int)height stride:(int)stride {
    if (!base || width < 32 || height < 32 || stride < width || stride > 8192 || height > 4096) return nil;
    ZXPlanarYUVLuminanceSource *source = [[ZXPlanarYUVLuminanceSource alloc]
        initWithYuvData:(int8_t *)base yuvDataLen:stride * height dataWidth:stride dataHeight:height
        left:0 top:0 width:width height:height reverseHorizontal:NO];
    ZXBinaryBitmap *image = [ZXBinaryBitmap binaryBitmapWithBinarizer:[ZXHybridBinarizer binarizerWithSource:source]];
    for (id<ZXReader> reader in _readers) {
        ZXResult *result = [reader decode:image hints:_hints error:NULL];
        [reader reset];
        if (!result.text.length) continue;
        for (NSUInteger i = 0; i < sizeof(types)/sizeof(*types); i++) {
            if (types[i] == result.barcodeFormat && [_hints containsFormat:types[i]])
                return @{@"format":SDFormats()[i], @"value":result.text};
        }
    }
    return nil;
}
@end
