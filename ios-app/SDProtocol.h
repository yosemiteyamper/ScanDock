#import <Foundation/Foundation.h>

NSString *SDNonce(void);
NSString *SDSign(NSString *key, NSString *message);
BOOL SDHex(NSString *value);
@interface SDProtocol : NSObject
@property(nonatomic, readonly) BOOL ready;
@property(nonatomic, readonly) NSUInteger pending;
@property(nonatomic, readonly) NSString *result;
- (id)initWithKey:(NSString *)key identifier:(NSString *)identifier;
// nil signals a protocol violation, an empty reply means no write is due.
- (NSString *)receive:(NSString *)line;
- (NSString *)encode:(NSDictionary *)entry;
@end
