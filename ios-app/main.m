#import "SDApp.h"

@implementation SDApp
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    [Prefs registerDefaults:@{@"continuous":@YES, @"beep":@YES, @"vibrate":@YES, @"formats":SDFormats(),
        @"cooldown":@0.6, @"duplicate":@3, @"suffix":@"enter", @"transport":@"Offline", @"host":@""}];
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES) lastObject];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    self.history = [[SDHistory alloc] initWithPath:[dir stringByAppendingPathComponent:@"scans.sqlite"]];
    self.link = [SDLink new];
    UITabBarController *tabs = [UITabBarController new];
    NSArray *titles = @[@"Scanner", @"Connection", @"History", @"Settings", @"About"];
    NSMutableArray *pages = [NSMutableArray array];
    for (int i = 0; i < 5; i++) {
        UIViewController *page = i ? (UIViewController *)[[SDPanel alloc] initWithPage:i] : [SDScanner new];
        page.title = i ? titles[i] : @"ScanDock";
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:page];
        nav.navigationBar.barStyle = UIBarStyleBlackOpaque;
        nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:titles[i]
            image:[UIImage imageNamed:[NSString stringWithFormat:@"tab%d", i]] tag:i];
        [pages addObject:nav];
    }
    tabs.viewControllers = pages;
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    if (!self.history) SDAlert(@"Storage unavailable", @"Scanning disabled. Check free space and Library permissions.");
    return YES;
}
- (void)applicationDidBecomeActive:(UIApplication *)app { [self.link start]; }
- (void)applicationWillResignActive:(UIApplication *)app { [self.link stop]; }
@end
int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([SDApp class])); }
}
