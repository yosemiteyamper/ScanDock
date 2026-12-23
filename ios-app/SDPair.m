#import "SDPair.h"
#import "SDProtocol.h"
#import "monocypher.h"
#import <Security/Security.h>
#import <CommonCrypto/CommonHMAC.h>

static NSString *const label = @"ScanDock Pair v1";

@implementation SDPair {
    uint8_t _secret[32];
    NSString *_commitment, *_public, *_candidate;
}
- (void)dealloc { crypto_wipe(_secret, sizeof(_secret)); }
- (NSString *)receive:(NSString *)line {
    NSArray *fields = [line componentsSeparatedByString:@" "];
    if (fields.count != 2 || _savedKey) return nil;
    NSString *verb = fields[0], *value = fields[1];
    if (value.length != 64 || !SDHex([value substringToIndex:32]) || !SDHex([value substringFromIndex:32])) return nil;
    if (!_commitment) {
        if (![verb isEqual:@"PAIR1"] || SecRandomCopyBytes(kSecRandomDefault,32,_secret)) return nil;
        uint8_t pub[32];
        crypto_x25519_public_key(pub, _secret);
        _public = SDHexString(pub,32);
        _commitment = value;
        return [NSString stringWithFormat:@"KEY %@\n", _public];
    }
    if (!_candidate) {
        if (![verb isEqual:@"OPEN"] || !SDMACEqual(_commitment, SDSign(label,value))) return nil;
        uint8_t peer[32], shared[32], zero[32] = {0}, prk[32], block[32];
        const char *encoded = value.UTF8String;
        for (int i=0; i<32; i++) {
            char byte[3] = {encoded[2*i], encoded[2*i+1], 0};
            peer[i] = (uint8_t)strtoul(byte, NULL, 16);
        }
        crypto_x25519(shared, _secret, peer);
        crypto_wipe(_secret, sizeof(_secret));
        if (crypto_verify32(shared, zero) == 0) return nil;
        // HKDF-SHA256, one expansion block bound to both public keys.
        NSString *info = [NSString stringWithFormat:@"PAIR1 %@ %@\x01", value, _public];
        CCHmac(kCCHmacAlgSHA256, label.UTF8String, label.length, shared, 32, prk);
        CCHmac(kCCHmacAlgSHA256, prk, 32, info.UTF8String, info.length, block);
        crypto_wipe(shared, sizeof(shared));
        crypto_wipe(prk, sizeof(prk));
        _candidate = SDHexString(block,16);
        uint32_t number = 0;
        for (int i=16; i<20; i++) number = (number << 8) | block[i];
        _code = [NSString stringWithFormat:@"%06u", (unsigned)(number % 1000000)];
        crypto_wipe(block, sizeof(block));
        return @"";
    }
    if (!_confirmed || ![verb isEqual:@"OK"] || !SDMACEqual(value,SDSign(_candidate,@"receiver confirmed"))) return nil;
    _savedKey = _candidate;
    return [NSString stringWithFormat:@"SAVED %@\n", SDSign(_candidate,@"saved")];
}
- (NSString *)confirm {
    if (!_code || _confirmed) return nil;
    _confirmed = YES;
    return [NSString stringWithFormat:@"YES %@\n", SDSign(_candidate,@"phone confirmed")];
}
@end
