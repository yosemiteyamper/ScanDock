#import <Foundation/Foundation.h>

extern NSString *const SDLinkChanged;
@interface SDLink : NSObject
@property(nonatomic, readonly) NSString *status;
@property(nonatomic, readonly) NSString *deviceID;
@property(nonatomic, readonly) BOOL ready;
@property(nonatomic, readonly) BOOL paired;
@property(nonatomic, readonly) BOOL pairing;
@property(nonatomic, readonly) NSString *pairCode;
- (void)startPairing;
- (void)confirmPairing;
- (void)start;
- (void)stop;
- (NSString *)send:(NSDictionary *)scan;
@end
