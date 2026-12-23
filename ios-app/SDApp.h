#import <UIKit/UIKit.h>
#import "SDHistory.h"
#import "SDDecoder.h"
#import "SDLink.h"

#define Prefs [NSUserDefaults standardUserDefaults]
@interface SDApp : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic,strong) SDHistory *history;
@property(nonatomic,strong) SDLink *link;
@end
#define App ((SDApp *)[UIApplication sharedApplication].delegate)
@interface SDScanner : UIViewController
@end
@interface SDPanel : UITableViewController <UIAlertViewDelegate>
- (id)initWithPage:(NSInteger)page;
@end
static inline void SDAlert(NSString *title, NSString *message) {
    [[[UIAlertView alloc] initWithTitle:title message:message delegate:nil cancelButtonTitle:@"OK"
                      otherButtonTitles:nil] show];
}
