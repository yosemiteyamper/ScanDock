#import <Foundation/Foundation.h>
NSArray *SDFormats(void);
@interface SDDecoder : NSObject
- (id)initWithFormats:(NSArray *)enabled;
- (NSDictionary *)decodeLuma:(const unsigned char *)base width:(int)width height:(int)height stride:(int)stride;
@end
