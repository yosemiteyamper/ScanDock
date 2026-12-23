#import "SDLink.h"
#import "SDProtocol.h"
#import <CoreBluetooth/CoreBluetooth.h>
#import <Security/Security.h>
#import <QuartzCore/QuartzCore.h>
#import <arpa/inet.h>
#import <fcntl.h>
#import <netinet/tcp.h>
#import <unistd.h>

NSString *const SDLinkChanged = @"SDLinkChanged";
static const int port = 48320;
static NSString *const serviceID = @"638dd100-df36-4b6b-98bb-40f1975cc170";
static NSString *const notifyID = @"638dd101-df36-4b6b-98bb-40f1975cc170";
static NSString *const writeID = @"638dd102-df36-4b6b-98bb-40f1975cc170";

static void closeFD(int *fd) { if (*fd >= 0) close(*fd); *fd = -1; }
static BOOL nonblocking(int fd) {
    int yes = 1;
    return fd >= 0 && !fcntl(fd, F_SETFL, O_NONBLOCK) &&
        !setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof(yes));
}
static int bound(int type, int number, in_addr_t address) {
    int fd = socket(AF_INET,type,0), yes = 1;
    struct sockaddr_in local = {0};
    local.sin_len = sizeof(local);
    local.sin_family = AF_INET;
    local.sin_addr.s_addr = htonl(address);
    local.sin_port = htons(number);
    if (!nonblocking(fd) || setsockopt(fd,SOL_SOCKET,SO_REUSEADDR,&yes,sizeof(yes)) ||
        bind(fd,(struct sockaddr *)&local,sizeof(local)) || (type == SOCK_STREAM && listen(fd,1)))
        closeFD(&fd);
    return fd;
}

@interface SDLink () <CBPeripheralManagerDelegate>
@property(nonatomic,copy,readwrite) NSString *status;
@end
@implementation SDLink {
    NSString *_key, *_mode;
    int _listener, _socket, _discovery;
    BOOL _connecting, _bluetooth;
    double _deadline, _lastReply, _lastSent, _retry;
    NSMutableData *_input, *_output;
    NSTimer *_timer;
    SDProtocol *_session;
    CBPeripheralManager *_manager;
    CBMutableCharacteristic *_tx, *_rx;
    CBCentral *_central;
}

- (NSDictionary *)query {
    return @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService:@"app.scandock.legacy",
        (__bridge id)kSecAttrAccount:@"receiver"};
}
- (NSString *)keyFile {
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES) lastObject];
    return [dir stringByAppendingPathComponent:@"ScanDock.pair"];
}
- (id)initWithKey:(NSString *)key identifier:(NSString *)identifier {
    if ((self = [super init])) {
        _key = [key copy];
        _deviceID = [identifier copy];
        _listener = _socket = _discovery = -1;
        _input = [NSMutableData data];
        _output = [NSMutableData data];
        _status = @"Offline";
    }
    return self;
}
- (id)init {
    if ((self = [self initWithKey:nil identifier:nil])) {
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        _deviceID = [defaults stringForKey:@"scannerID"];
        if (!SDHex(_deviceID)) {
            _deviceID = SDNonce();
            if (_deviceID) [defaults setObject:_deviceID forKey:@"scannerID"];
        }
        NSMutableDictionary *q = [[self query] mutableCopy];
        q[(__bridge id)kSecReturnData] = @YES;
        CFTypeRef data = NULL;
        if (SecItemCopyMatching((__bridge CFDictionaryRef)q,&data) == errSecSuccess)
            _key = [[NSString alloc] initWithData:CFBridgingRelease(data) encoding:NSASCIIStringEncoding];
        NSString *local = [NSString stringWithContentsOfFile:[self keyFile] encoding:NSASCIIStringEncoding error:NULL];
        if (SDHex(local)) _key = local;
    }
    return self;
}
- (BOOL)paired { return SDHex(_key); }
- (BOOL)ready { return _session.ready; }
- (BOOL)saveKey:(NSString *)key {
    key = [[[key lowercaseString] stringByReplacingOccurrencesOfString:@" " withString:@""]
        stringByReplacingOccurrencesOfString:@"-" withString:@""];
    if (!SDHex(key)) return NO;
    NSMutableDictionary *q = [[self query] mutableCopy];
    NSData *value = [key dataUsingEncoding:NSASCIIStringEncoding];
    NSDictionary *attrs = @{(__bridge id)kSecValueData:value,
                            (__bridge id)kSecAttrAccessible:(__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly};
    OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)q,(__bridge CFDictionaryRef)attrs);
    if (status == errSecItemNotFound) {
        [q addEntriesFromDictionary:attrs];
        status = SecItemAdd((__bridge CFDictionaryRef)q,NULL);
    }
    if (status != errSecSuccess) {
        // Ad-hoc jailbreak installs may lack a Keychain access group.
        if (![value writeToFile:[self keyFile] options:NSDataWritingAtomic|NSDataWritingFileProtectionComplete error:NULL])
            return NO;
        [[NSURL fileURLWithPath:[self keyFile]] setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:NULL];
    } else [[NSFileManager defaultManager] removeItemAtPath:[self keyFile] error:NULL];
    _key = key;
    return YES;
}
- (void)show:(NSString *)s {
    if (![_status isEqual:s]) {
        self.status = s;
        [[NSNotificationCenter defaultCenter] postNotificationName:SDLinkChanged object:self];
    }
}
- (void)disconnect {
    closeFD(&_socket);
    closeFD(&_discovery);
    closeFD(&_listener);
    _connecting = NO;
    _session = nil;
    _central = nil;
    _input.length = _output.length = 0;
    _manager.delegate = nil;
    if (_manager.state == CBPeripheralManagerStatePoweredOn) {
        [_manager stopAdvertising];
        [_manager removeAllServices];
    }
    _manager = nil;
    _tx = _rx = nil;
}
- (void)stop {
    [_timer invalidate];
    _timer = nil;
    [self disconnect];
    [self show:@"Offline"];
}
- (void)retry:(NSString *)reason {
    [self disconnect];
    [self show:[NSString stringWithFormat:@"%@ • %@",_mode,reason]];
    _retry = CACurrentMediaTime() + 2.5;
}
- (void)start {
    [self stop];
    _mode = [[NSUserDefaults standardUserDefaults] stringForKey:@"transport"];
    if ([_mode isEqual:@"Offline"]) return;
    if (!self.paired || !_deviceID) { [self show:@"Enter receiver key"]; return; }
    _bluetooth = [_mode isEqual:@"Bluetooth"];
    _timer = [NSTimer scheduledTimerWithTimeInterval:0.1 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    [self begin];
}
- (void)begin {
    _retry = 0;
    if (_bluetooth) {
        [self show:@"Bluetooth • Starting"];
        _manager = [[CBPeripheralManager alloc] initWithDelegate:self queue:nil];
    } else if ([_mode isEqual:@"USB"]) {
        _listener = bound(SOCK_STREAM,port,INADDR_LOOPBACK);
        if (_listener < 0) [self retry:@"Port busy"];
        else [self show:@"USB • Waiting for cable"];
    } else {
        NSString *host = [[NSUserDefaults standardUserDefaults] stringForKey:@"host"];
        if (host.length) {
            struct in_addr address;
            if (inet_pton(AF_INET,host.UTF8String,&address) == 1) [self connect:address];
            else [self retry:@"Invalid address"];
        } else {
            _discovery = bound(SOCK_DGRAM,port+1,INADDR_ANY);
            if (_discovery < 0) [self retry:@"Discovery failed"];
            else [self show:@"Wi-Fi • Finding receiver"];
        }
    }
}
- (void)connect:(struct in_addr)address {
    closeFD(&_discovery);
    struct sockaddr_in peer = {0};
    peer.sin_family = AF_INET;
    peer.sin_len = sizeof(peer);
    peer.sin_addr = address;
    peer.sin_port = htons(port);
    _socket = socket(AF_INET,SOCK_STREAM,0);
    if (!nonblocking(_socket)) { [self retry:@"Socket unavailable"]; return; }
    if (!connect(_socket,(struct sockaddr *)&peer,sizeof(peer))) [self handshake];
    else if (errno == EINPROGRESS) {
        _connecting = YES;
        _deadline = CACurrentMediaTime()+6;
        [self show:@"Wi-Fi • Connecting"];
    } else [self retry:@"Receiver unavailable"];
}
- (void)handshake {
    _connecting = NO;
    if (_socket >= 0) {
        int yes = 1;
        setsockopt(_socket,IPPROTO_TCP,TCP_NODELAY,&yes,sizeof(yes));
    }
    _session = [[SDProtocol alloc] initWithKey:_key identifier:_deviceID];
    _lastReply = _lastSent = CACurrentMediaTime();
    [self show:[_mode stringByAppendingString:@" • Authenticating"]];
}
- (void)tick:(NSTimer *)timer {
    double now = CACurrentMediaTime();
    if (_retry) {
        if (now >= _retry) [self begin];
        return;
    }
    if (_listener >= 0) {
        _socket = accept(_listener,NULL,NULL);
        if (_socket < 0) {
            if (errno != EAGAIN && errno != EINTR) [self retry:@"Listener error"];
            return;
        }
        closeFD(&_listener);
        if (!nonblocking(_socket)) { [self retry:@"Socket error"]; return; }
        [self handshake];
    }
    if (_discovery >= 0) {
        char packet[100];
        struct sockaddr_in peer = {0};
        socklen_t len = sizeof(peer);
        ssize_t n = recvfrom(_discovery,packet,sizeof(packet),0,(struct sockaddr *)&peer,&len);
        if (n < 0 && errno != EAGAIN && errno != EINTR) [self retry:@"Discovery lost"];
        if (n == 68) {
            NSString *expected = [@"SD1 " stringByAppendingString:SDSign(_key,@"SD1 discover")];
            if (!memcmp(packet,expected.UTF8String,68)) [self connect:peer.sin_addr];
        }
        return;
    }
    if (_connecting) {
        fd_set writes;
        FD_ZERO(&writes);
        FD_SET(_socket,&writes);
        struct timeval tv = {0};
        if (select(_socket+1,NULL,&writes,NULL,&tv) > 0) {
            int error = 0;
            socklen_t len = sizeof(error);
            if (getsockopt(_socket,SOL_SOCKET,SO_ERROR,&error,&len) || error) [self retry:@"Connection failed"];
            else [self handshake];
        } else if (now > _deadline) [self retry:@"Timed out"];
        return;
    }
    if (!_session) return;
    if (_socket >= 0) {
        unsigned char bytes[4096];
        ssize_t n = recv(_socket,bytes,sizeof(bytes),0);
        if (n > 0) [self feed:[NSData dataWithBytes:bytes length:n]];
        else if (!n || (errno != EAGAIN && errno != EINTR)) {
            [self retry:self.ready ? @"Disconnected" : @"Check receiver key"];
            return;
        }
    }
    if (!_session) return;
    if (now-_lastReply > (self.ready ? 18 : 8)) { [self retry:@"Timed out"]; return; }
    if (self.ready && !_session.pending && now-_lastSent > 6) [self queue:[_session encode:nil]];
    [self flush];
}
- (void)feed:(NSData *)chunk {
    [_input appendData:chunk];
    while (_input.length && _session) {
        const unsigned char *start = _input.bytes;
        const unsigned char *end = memchr(start,'\n',_input.length);
        if (!end) { if (_input.length > 1024) [self retry:@"Frame too large"]; return; }
        NSUInteger n = end-start;
        NSString *line = [[NSString alloc] initWithBytes:start length:n encoding:NSASCIIStringEncoding];
        [_input replaceBytesInRange:NSMakeRange(0,n+1) withBytes:NULL length:0];
        BOOL wasReady = self.ready;
        NSString *reply = line ? [_session receive:line] : nil;
        if (!reply) { [self retry:@"Authentication failed"]; return; }
        _lastReply = CACurrentMediaTime();
        if (reply.length) [self queue:reply];
        if (!wasReady && self.ready) [self show:[_mode stringByAppendingString:@" • Connected"]];
        if (_session.result) {
            NSDictionary *labels = @{@"typed":@"Typed", @"stored":@"Receiver history", @"failed":@"Typing failed",
                                     @"blocked":@"Input blocked", @"duplicate":@"Already received"};
            [self show:[NSString stringWithFormat:@"%@ • %@",_mode,labels[_session.result]]];
        }
    }
}
- (NSString *)send:(NSDictionary *)scan {
    if (!self.ready) return @"Saved locally";
    NSMutableDictionary *payload = [scan mutableCopy];
    payload[@"suffix"] = [[NSUserDefaults standardUserDefaults] stringForKey:@"suffix"];
    NSString *line = [_session encode:payload];
    if (!line) return @"Local only • Busy or too long";
    [self show:[_mode stringByAppendingString:@" • Awaiting receipt"]];
    [self queue:line];
    return @"Saved on iPhone";
}
- (void)queue:(NSString *)line {
    if (!line) return;
    _lastSent = CACurrentMediaTime();
    [_output appendData:[line dataUsingEncoding:NSUTF8StringEncoding]];
    [self flush];
}
- (void)flush {
    if (!_output.length) return;
    if (_bluetooth) {
        while (_central && _output.length) {
            NSRange range = NSMakeRange(0,MIN(20u,_output.length));
            if (![_manager updateValue:[_output subdataWithRange:range] forCharacteristic:_tx
                 onSubscribedCentrals:@[_central]]) break;
            [_output replaceBytesInRange:range withBytes:NULL length:0];
        }
    } else if (_socket >= 0) {
        ssize_t n = send(_socket,_output.bytes,_output.length,0);
        if (n > 0) [_output replaceBytesInRange:NSMakeRange(0,n) withBytes:NULL length:0];
        else if (n == 0 || (errno != EAGAIN && errno != EINTR)) [self retry:@"Write failed"];
    }
}
- (void)peripheralManagerDidUpdateState:(CBPeripheralManager *)manager {
    if (manager != _manager) return;
    if (manager.state != CBPeripheralManagerStatePoweredOn) {
        _session = nil;
        _central = nil;
        _input.length = _output.length = 0;
        [self show:manager.state == CBPeripheralManagerStateUnsupported ? @"Bluetooth unsupported" : @"Bluetooth unavailable"];
        return;
    }
    CBMutableService *service = [[CBMutableService alloc] initWithType:[CBUUID UUIDWithString:serviceID] primary:YES];
    _tx = [[CBMutableCharacteristic alloc] initWithType:[CBUUID UUIDWithString:notifyID]
        properties:CBCharacteristicPropertyNotify value:nil permissions:0];
    _rx = [[CBMutableCharacteristic alloc] initWithType:[CBUUID UUIDWithString:writeID]
        properties:CBCharacteristicPropertyWrite value:nil permissions:CBAttributePermissionsWriteable];
    service.characteristics = @[_tx,_rx];
    [manager addService:service];
}
- (void)peripheralManager:(CBPeripheralManager *)manager didAddService:(CBService *)service error:(NSError *)error {
    if (manager != _manager) return;
    if (error) { [self retry:@"GATT unavailable"]; return; }
    [manager startAdvertising:@{CBAdvertisementDataServiceUUIDsKey:@[service.UUID],CBAdvertisementDataLocalNameKey:@"ScanDock"}];
}
- (void)peripheralManagerDidStartAdvertising:(CBPeripheralManager *)manager error:(NSError *)error {
    if (manager != _manager) return;
    if (error) [self retry:@"Advertising failed"];
    else if (!_central) [self show:@"Bluetooth • Discoverable"];
}
- (void)peripheralManager:(CBPeripheralManager *)m central:(CBCentral *)central didSubscribeToCharacteristic:(CBCharacteristic *)ch {
    if (m != _manager || _central || ![ch.UUID isEqual:_tx.UUID]) return;
    _central = central;
    [m stopAdvertising];
    [self handshake];
}
- (void)peripheralManager:(CBPeripheralManager *)m central:(CBCentral *)central didUnsubscribeFromCharacteristic:(CBCharacteristic *)ch {
    if (m == _manager && [central isEqual:_central]) [self retry:@"Disconnected"];
}
- (void)peripheralManager:(CBPeripheralManager *)m didReceiveWriteRequests:(NSArray *)requests {
    if (m != _manager || !requests.count) return;
    for (CBATTRequest *r in requests) {
        if (![r.central isEqual:_central] || ![r.characteristic.UUID isEqual:_rx.UUID] ||
            r.offset || !r.value.length || r.value.length > 20) {
            [m respondToRequest:requests[0] withResult:CBATTErrorWriteNotPermitted];
            return;
        }
    }
    [m respondToRequest:requests[0] withResult:CBATTErrorSuccess];
    for (CBATTRequest *r in requests) if (_session) [self feed:r.value];
}
- (void)peripheralManagerIsReadyToUpdateSubscribers:(CBPeripheralManager *)manager {
    if (manager == _manager) [self flush];
}
@end
