#import "SDApp.h"
#import <arpa/inet.h>
#import <sys/sysctl.h>

@implementation SDPanel {
    NSInteger _page;
    NSArray *_rows;
    NSDateFormatter *_date;
    UIAlertView *_comparison;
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
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (_page == 1 && App.link.pairing) [App.link start];
}
- (void)refresh {
    if (_page == 1) {
        NSString *code = App.link.pairCode;
        if (_comparison && !code) {
            _comparison.delegate = nil;
            [_comparison dismissWithClickedButtonIndex:0 animated:NO];
            _comparison = nil;
        }
        if (code && !_comparison) {
            _comparison = [[UIAlertView alloc] initWithTitle:code
                message:@"Only confirm if Receiver shows these same six digits. This replaces any previous pairing."
                delegate:self cancelButtonTitle:@"Cancel" otherButtonTitles:@"Match",nil];
            [_comparison show];
        }
    }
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
    if (_page == 3) return section == 0 ? 4 : (section == 1 ? 2 : (section == 2 ? 3 : SDFormats().count));
    return 8;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (_page == 1) return @[@"Receiver", @"Connection method", @"Pair and test"][section];
    if (_page == 3) return @[@"Scanning", @"Timing • tap to change", @"Keyboard suffix", @"Barcode formats"][section];
    if (_page == 4) return @"ScanDock • Old hardware. New purpose.";
    return nil;
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (_page == 1 && section == 2) return @"Choose Pair iPhone on the computer. Compare both codes within 90 seconds. Leave IP blank for Wi-Fi discovery.";
    if (_page == 2) return @"Latest 500 scans. CSV includes all sessions. Import values as text.";
    if (_page == 3 && section == 0) return @"Volume trigger waits for +, − or a tap. Each press allows one scan within 5 seconds. Use an intermediate media volume.";
    if (_page == 3 && section == 3) return @"UPC-A and zero-prefixed EAN-13 look identical. Disable UPC-A to always read 13 digits.";
    if (_page == 4) return @"Offline by design. ZXingObjC 3.1.0 • Apache 2.0. Monocypher 4.0.2 • BSD. See bundle notices.";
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
            label.text = @[App.link.pairing ? @"Cancel pairing" : @"Pair receiver", @"Wi-Fi IPv4 address", @"Test and reconnect"][row];
            NSString *host = [Prefs stringForKey:@"host"];
            detail.text = row == 0 ? (App.link.pairing ? App.link.status : App.link.paired ? @"Saved • Tap to replace" : @"Compare six digits") :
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
            label.text = @[@"Continuous", @"Sound", @"Vibration", @"Volume trigger"][row];
            UISwitch *toggle = [UISwitch new];
            toggle.tag = row;
            toggle.on = [Prefs boolForKey:@[@"continuous",@"beep",@"vibrate",@"volumeTrigger"][row]];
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
    [Prefs setBool:sender.on forKey:@[@"continuous",@"beep",@"vibrate",@"volumeTrigger"][sender.tag]];
    if (sender.on && (sender.tag == 0 || sender.tag == 3)) {
        [Prefs setBool:NO forKey:sender.tag == 0 ? @"volumeTrigger" : @"continuous"];
        [self refresh];
    }
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)ip {
    NSInteger row = ip.row, sec = ip.section;
    [tableView deselectRowAtIndexPath:ip animated:YES];
    if (_page == 1) {
        if (sec == 1) {
            [Prefs setObject:@[@"Offline",@"Wi-Fi",@"USB",@"Bluetooth"][row] forKey:@"transport"];
            [App.link start];
        } else if (sec == 2 && row == 2) [App.link start];
        else if (sec == 2 && !row) {
            if (App.link.pairing) [App.link start]; else [App.link startPairing];
        } else if (sec == 2) {
            if (App.link.pairing) [App.link start];
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Receiver IPv4"
                message:@"Leave blank to discover" delegate:self cancelButtonTitle:@"Cancel" otherButtonTitles:@"Save",nil];
            alert.alertViewStyle = UIAlertViewStylePlainTextInput;
            UITextField *input = [alert textFieldAtIndex:0];
            input.autocorrectionType = UITextAutocorrectionTypeNo;
            input.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
            input.text = [Prefs stringForKey:@"host"];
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
    if (alert == _comparison) {
        _comparison = nil;
        if (button && [alert.title isEqual:App.link.pairCode]) [App.link confirmPairing];
        else [App.link start];
        return;
    }
    if (!button || alert.alertViewStyle != UIAlertViewStylePlainTextInput) return;
    NSString *value = [[alert textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    struct in_addr addr;
    if (value.length && inet_pton(AF_INET,value.UTF8String,&addr) != 1) {
        SDAlert(@"Invalid address", @"Use an IPv4 address or leave it blank."); return;
    }
    [Prefs setObject:value forKey:@"host"];
    [App.link start];
    [self refresh];
}
@end
