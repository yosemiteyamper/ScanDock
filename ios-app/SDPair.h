#import <Foundation/Foundation.h>

@interface SDPair : NSObject
@property(nonatomic,readonly) NSString *code;
@property(nonatomic,readonly) NSString *savedKey;
@property(nonatomic,readonly) BOOL confirmed;
- (NSString *)receive:(NSString *)line;
- (NSString *)confirm;
@end
