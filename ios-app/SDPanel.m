#import "SDApp.h"
#import <arpa/inet.h>
#import <sys/sysctl.h>

@implementation SDPanel {
    NSInteger _page;
    NSArray *_rows;
    NSDateFormatter *_date;
}
- (id)initWithPage:(NSInteger)page {
    if ((self = [super initWithStyle:page == 2 ? UITableViewStylePlain : UITableViewStyleGrouped])) _page = page;
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    if (_page == 1 || _page == 4)
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refresh) name:SDLinkChanged object:nil];
    if (_page == 2) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Export CSV"
            style:UIBarButtonItemStyleBordered target:self action:@selector(export)];
        _date = [NSDateFormatter new];
        _date.dateFormat = @"dd MMM  HH:mm:ss";
    }
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self refresh]; }
- (void)refresh {
    if (_page == 2) _rows = [App.history recent:500];
    [self.tableView reloadData];
}
- (void)export {
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) lastObject];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    NSString *file = [dir stringByAppendingPathComponent:@"ScanDock.csv"];
    if (![App.history exportCSV:file]) { SDAlert(@"Export failed", @"Check free space and Documents permissions."); return; }
    UIActivityViewController *share = [[UIActivityViewController alloc]
        initWithActivityItems:@[[NSURL fileURLWithPath:file]] applicationActivities:nil];
    [self presentViewController:share animated:YES completion:nil];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return _page == 3 ? 4 : (_page == 1 ? 3 : 1);
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (_page == 1) return section == 0 ? 1 : (section == 1 ? 4 : 3);
    if (_page == 2) return MAX(1, _rows.count);
    if (_page == 3) return section == 0 ? 3 : (section == 1 ? 2 : (section == 2 ? 3 : SDFormats().count));
    return 8;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (_page == 1) return @[@"Receiver", @"Connection method", @"Pair and test"][section];
    if (_page == 3) return @[@"Scanning", @"Timing • tap to change", @"Keyboard suffix", @"Barcode formats"][section];
    if (_page == 4) return @"ScanDock • Old hardware. New purpose.";
    return nil;
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (_page == 1 && section == 2) return @"Enter the receiver key once. Leave the IP blank for Wi-Fi discovery. USB uses port 48320. Keep this app open while scanning.";
    if (_page == 2) return @"Latest 500 scans. CSV includes all sessions. Import values as text.";
    if (_page == 3 && section == 3) return @"UPC-A and zero-prefixed EAN-13 look identical. Disable UPC-A to always read 13 digits.";
    if (_page == 4) return @"Offline by design. ZXingObjC 3.1.0 • Apache 2.0. See COPYING and NOTICE in the application bundle.";
    return nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSInteger row = ip.row, sec = ip.section;
    UITableViewCellStyle style = (_page <= 2 && !(sec == 1)) ? UITableViewCellStyleSubtitle : UITableViewCellStyleValue1;
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:style reuseIdentifier:nil];
    UILabel *label = c.textLabel, *detail = c.detailTextLabel;
    label.adjustsFontSizeToFitWidth = YES;
    detail.adjustsFontSizeToFitWidth = YES;
    if (_page == 1) {
        if (!sec) {
            label.text = App.link.status;
            detail.text = App.link.ready ? @"Authenticated" : @"Scans are saved locally";
        } else if (sec == 1) {
            label.text = @[@"Offline",@"Wi-Fi",@"USB",@"Bluetooth"][row];
            if ([label.text isEqual:[Prefs stringForKey:@"transport"]]) c.accessoryType = UITableViewCellAccessoryCheckmark;
        } else {
            label.text = @[@"Receiver key", @"Wi-Fi IPv4 address", @"Test and reconnect"][row];
            NSString *host = [Prefs stringForKey:@"host"];
            detail.text = row == 0 ? (App.link.paired ? @"Saved • Tap to replace" : @"Tap to pair") :
                          row == 1 ? (host.length ? host : @"Automatic discovery") : @"Restarts the selected method";
            c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else if (_page == 2) {
        if (!_rows.count) { label.text = @"No scans yet"; return c; }
        NSDictionary *entry = _rows[row];
        label.text = entry[@"value"];
        detail.text = [NSString stringWithFormat:@"%@   •   %@", [_date stringFromDate:entry[@"date"]], entry[@"format"]];
        c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (_page == 3) {
        if (sec == 0) {
            label.text = @[@"Continuous", @"Sound", @"Vibration"][row];
            UISwitch *toggle = [UISwitch new];
            toggle.tag = row;
            toggle.on = [Prefs boolForKey:@[@"continuous",@"beep",@"vibrate"][row]];
            [toggle addTarget:self action:@selector(changeSwitch:) forControlEvents:UIControlEventValueChanged];
            c.accessoryView = toggle;
        } else if (sec == 1) {
            label.text = row ? @"Block repeats" : @"Cooldown";
            double n = [Prefs doubleForKey:row ? @"duplicate" : @"cooldown"];
            detail.text = n ? [NSString stringWithFormat:@"%.1f s", n] : @"Off";
        } else {
            label.text = sec == 2 ? @[@"Enter",@"Tab",@"None"][row] : SDFormats()[row];
            if (sec == 2 ? [[label.text lowercaseString] isEqual:[Prefs stringForKey:@"suffix"]] :
                [[Prefs arrayForKey:@"formats"] containsObject:label.text]) c.accessoryType = UITableViewCellAccessoryCheckmark;
        }
    } else {
        char model[128] = {0};
        size_t size = sizeof(model);
        sysctlbyname("hw.machine", model, &size, NULL, 0);
        label.text = @[@"Version",@"Device",@"iOS",@"Target",@"Scanner ID",@"Link",@"Session",@"Decoder"][row];
        detail.text = @[[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"],
            [NSString stringWithUTF8String:model], [UIDevice currentDevice].systemVersion, @"ARMv7 • iOS 6.0",
            [App.link.deviceID substringToIndex:8], App.link.status, [NSString stringWithFormat:@"%lu scans",(unsigned long)App.history.count],
            @"ZXingObjC 3.1.0"][row];
    }
    return c;
}
- (void)changeSwitch:(UISwitch *)sender {
    [Prefs setBool:sender.on forKey:@[@"continuous",@"beep",@"vibrate"][sender.tag]];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)ip {
    NSInteger row = ip.row, sec = ip.section;
    [tableView deselectRowAtIndexPath:ip animated:YES];
    if (_page == 1) {
        if (sec == 1) {
            [Prefs setObject:@[@"Offline",@"Wi-Fi",@"USB",@"Bluetooth"][row] forKey:@"transport"];
            [App.link start];
        } else if (sec == 2 && row == 2) [App.link start];
        else if (sec == 2) {
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:row ? @"Receiver IPv4" : @"Receiver key"
                message:row ? @"Leave blank to discover" : @"32 hexadecimal characters from Receiver"
                delegate:self cancelButtonTitle:@"Cancel" otherButtonTitles:@"Save",nil];
            alert.alertViewStyle = row ? UIAlertViewStylePlainTextInput : UIAlertViewStyleSecureTextInput;
            alert.tag = row;
            UITextField *input = [alert textFieldAtIndex:0];
            input.autocorrectionType = UITextAutocorrectionTypeNo;
            input.keyboardType = row ? UIKeyboardTypeNumbersAndPunctuation : UIKeyboardTypeASCIICapable;
            if (row) input.text = [Prefs stringForKey:@"host"];
            [alert show];
        }
    } else if (_page == 2 && _rows.count) {
        SDAlert(_rows[row][@"format"], _rows[row][@"value"]);
    } else if (_page == 3) {
        if (sec == 1) {
            NSString *key = row ? @"duplicate" : @"cooldown";
            NSArray *choices = row ? @[@0,@1,@3,@5,@10,@30,@60] : @[@0,@0.2,@0.4,@0.6,@1,@2,@5];
            NSUInteger idx = [choices indexOfObject:[Prefs objectForKey:key]];
            [Prefs setObject:choices[(idx+1)%choices.count] forKey:key];
        } else if (sec == 2) [Prefs setObject:@[@"enter",@"tab",@"none"][row] forKey:@"suffix"];
        else if (sec == 3) {
            NSMutableArray *formats = [[Prefs arrayForKey:@"formats"] mutableCopy];
            NSString *type = SDFormats()[row];
            if (![formats containsObject:type]) [formats addObject:type];
            else if (formats.count > 1) [formats removeObject:type];
            else SDAlert(@"One format required", @"Enable another format first.");
            [Prefs setObject:formats forKey:@"formats"];
        }
    }
    [self refresh];
}
- (void)alertView:(UIAlertView *)alert clickedButtonAtIndex:(NSInteger)button {
    if (!button) return;
    NSString *value = [[alert textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (alert.tag) {
        struct in_addr addr;
        if (value.length && inet_pton(AF_INET,value.UTF8String,&addr) != 1) {
            SDAlert(@"Invalid address", @"Use an IPv4 address or leave it blank."); return;
        }
        [Prefs setObject:value forKey:@"host"];
    } else if (![App.link saveKey:value]) {
        SDAlert(@"Key not saved", @"Check the 32 hex characters and Keychain access."); return;
    }
    [App.link start];
    [self refresh];
}
@end
