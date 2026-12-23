#import <Foundation/Foundation.h>

@interface SDHistory : NSObject
@property(nonatomic, readonly) NSUInteger count;
@property(nonatomic, readonly) BOOL failed;
- (id)initWithPath:(NSString *)path;
- (void)newSession;
- (NSDictionary *)accept:(NSDictionary *)scan at:(double)now cooldown:(double)cooldown duplicate:(double)window;
- (NSArray *)recent:(int)limit;
- (BOOL)exportCSV:(NSString *)path;
@end
