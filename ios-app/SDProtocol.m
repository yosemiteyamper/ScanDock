#import "SDProtocol.h"
#import <CommonCrypto/CommonHMAC.h>
#import <Security/Security.h>

NSString *SDHexString(const unsigned char *bytes, NSUInteger n) {
    if (n > 32) return nil;
    char text[65];
    const char digits[] = "0123456789abcdef";
    for (NSUInteger i=0; i<n; i++) {
        text[2*i] = digits[bytes[i]>>4];
        text[2*i+1] = digits[bytes[i]&15];
    }
    text[2*n] = 0;
    return [NSString stringWithUTF8String:text];
}

NSString *SDNonce(void) {
    uint8_t bytes[16];
    if (SecRandomCopyBytes(kSecRandomDefault, sizeof(bytes), bytes) != 0) return nil;
    return SDHexString(bytes, sizeof(bytes));
}

NSString *SDSign(NSString *key, NSString *message) {
    unsigned char bytes[32];
    NSData *k = [key dataUsingEncoding:NSUTF8StringEncoding];
    NSData *m = [message dataUsingEncoding:NSUTF8StringEncoding];
    CCHmac(kCCHmacAlgSHA256, k.bytes, k.length, m.bytes, m.length, bytes);
    return SDHexString(bytes, sizeof(bytes));
}

BOOL SDHex(NSString *value) {
    return value.length == 32 && [value rangeOfCharacterFromSet:
        [[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet]].location == NSNotFound;
}

BOOL SDMACEqual(NSString *left, NSString *right) {
    NSData *a = [left dataUsingEncoding:NSASCIIStringEncoding], *b = [right dataUsingEncoding:NSASCIIStringEncoding];
    if (a.length != 64 || b.length != 64) return NO;
    const unsigned char *l = a.bytes, *r = b.bytes;
    volatile unsigned char diff = 0;
    for (int i=0; i<64; i++) diff |= l[i] ^ r[i];
    return diff == 0;
}

@implementation SDProtocol {
    NSString *_key, *_identifier, *_context;
    NSUInteger _sent, _acked;
    NSMutableArray *_pings;
}
- (id)initWithKey:(NSString *)key identifier:(NSString *)identifier {
    if (!SDHex(key) || !SDHex(identifier)) return nil;
    if ((self = [super init])) {
        _key = [key copy];
        _identifier = [identifier copy];
        _pings = [NSMutableArray array];
    }
    return self;
}
- (NSUInteger)pending { return _sent - _acked; }
- (NSString *)receive:(NSString *)line {
    NSArray *p = [line componentsSeparatedByString:@" "];
    _result = nil;
    if (!_context) {
        if (p.count != 2 || ![p[0] isEqual:@"SD1"] || !SDHex(p[1])) return nil;
        NSString *nonce = SDNonce();
        if (!nonce) return nil;
        _context = [NSString stringWithFormat:@"%@ %@ %@", line, _identifier, nonce];
        return [NSString stringWithFormat:@"H %@ %@ %@\n", _identifier, nonce,
            SDSign(_key, [@"H " stringByAppendingString:_context])];
    }
    if (!_ready) {
        if (p.count != 2 || ![p[0] isEqual:@"R"] ||
            !SDMACEqual(p[1], SDSign(_key, [@"R " stringByAppendingString:_context]))) return nil;
        _ready = YES;
        return @"";
    }
    if (!self.pending || p.count != 3 || ![p[1] isEqual:[@(_acked + 1) stringValue]]) return nil;
    NSString *body = [NSString stringWithFormat:@"A %@ %@ %@", _context, p[1], p[2]];
    if (!SDMACEqual(p[0], SDSign(_key,body))) return nil;
    if ([_pings[0] boolValue]) {
        if (![p[2] isEqual:@"pong"]) return nil;
    } else {
        if (![@[@"stored",@"typed",@"blocked",@"failed",@"duplicate"] containsObject:p[2]]) return nil;
        _result = p[2];
    }
    [_pings removeObjectAtIndex:0];
    _acked++;
    return @"";
}
- (NSString *)encode:(NSDictionary *)entry {
    if (!_ready || self.pending >= 16) return nil;
    NSString *data = @"ping";
    if (entry) {
        if ([entry[@"value"] lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > 8192) return nil;
        NSData *bytes = [NSJSONSerialization dataWithJSONObject:entry options:0 error:NULL];
        if (!bytes || bytes.length > 16280) return nil;
        data = [[NSString alloc] initWithData:bytes encoding:NSUTF8StringEncoding];
    }
    _sent++;
    [_pings addObject:@(entry == nil)];
    NSString *body = [NSString stringWithFormat:@"%lu %@", (unsigned long)_sent, data];
    return [NSString stringWithFormat:@"%@ %@\n",
        SDSign(_key,[NSString stringWithFormat:@"D %@ %@",_context,body]), body];
}
@end
