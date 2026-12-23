#import "SDApp.h"
#import "SDTrigger.h"
#import <MediaPlayer/MediaPlayer.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <QuartzCore/QuartzCore.h>

@interface SDScanner () <AVCaptureVideoDataOutputSampleBufferDelegate>
@end

@implementation SDScanner {
    AVCaptureSession *_session;
    AVCaptureDevice *_camera;
    AVCaptureVideoPreviewLayer *_preview;
    dispatch_queue_t _work;
    SDDecoder *_decoder;
    NSMutableData *_pixels;
    UILabel *_state, *_last, *_details, *_count;
    UIButton *_trigger;
    UIBarButtonItem *_torch;
    AVAudioPlayer *_success, *_failure;
    BOOL _active, _visible, _paused, _lit;
    unsigned _generation, _readerGeneration;
    double _previous, _decodeUntil;
    unsigned _decodeTicket;
    SDTrigger _gate;
    BOOL _triggerMode;
    MPMusicPlayerController *_player;
    float _baseline;
}

- (UILabel *)label:(CGRect)frame size:(int)size {
    UILabel *label = [[UILabel alloc] initWithFrame:frame];
    label.backgroundColor = [UIColor clearColor];
    label.font = [UIFont boldSystemFontOfSize:size];
    label.textColor = [UIColor whiteColor];
    label.textAlignment = NSTextAlignmentCenter;
    label.adjustsFontSizeToFitWidth = YES;
    [self.view addSubview:label];
    return label;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.11 alpha:1];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Reset"
        style:UIBarButtonItemStyleBordered target:self action:@selector(reset)];
    _torch = [[UIBarButtonItem alloc] initWithTitle:@"Light" style:UIBarButtonItemStyleBordered
        target:self action:@selector(torch)];
    self.navigationItem.rightBarButtonItem = _torch;
    _work = dispatch_queue_create("app.scandock.capture", DISPATCH_QUEUE_SERIAL);
    _session = [AVCaptureSession new];
    _preview = [AVCaptureVideoPreviewLayer layerWithSession:_session];
    _preview.videoGravity = AVLayerVideoGravityResizeAspectFill;
    _preview.frame = CGRectMake(0,0,320,228);
    [self.view.layer addSublayer:_preview];
    UIImageView *guide = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"finder"]];
    guide.frame = _preview.frame;
    [self.view addSubview:guide];
    _state = [self label:CGRectMake(0,0,320,26) size:13];
    _state.backgroundColor = [UIColor colorWithWhite:0 alpha:0.68];
    _count = [self label:CGRectMake(7,199,306,25) size:13];
    _last = [self label:CGRectMake(12,234,296,36) size:27];
    _last.font = [UIFont fontWithName:@"Courier-Bold" size:27];
    _last.minimumScaleFactor = 0.54;
    _last.lineBreakMode = NSLineBreakByTruncatingMiddle;
    _last.text = @"Ready";
    _details = [self label:CGRectMake(8,270,304,22) size:13];
    _details.textColor = [UIColor colorWithRed:0.67 green:0.83 blue:0.94 alpha:1];
    _details.text = @"Center the code inside the brackets";
    _trigger = [UIButton buttonWithType:UIButtonTypeCustom];
    _trigger.frame = CGRectMake(12,302,296,54);
    [_trigger setBackgroundImage:[UIImage imageNamed:@"trigger"] forState:UIControlStateNormal];
    _trigger.titleLabel.font = [UIFont boldSystemFontOfSize:20];
    [_trigger setTitleShadowColor:[UIColor colorWithWhite:0 alpha:0.7] forState:UIControlStateNormal];
    _trigger.titleLabel.shadowOffset = CGSizeMake(0,-1);
    [_trigger addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_trigger];
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(activate) name:UIApplicationDidBecomeActiveNotification object:nil];
    [nc addObserver:self selector:@selector(suspendScanner) name:UIApplicationWillResignActiveNotification object:nil];
    [nc addObserver:self selector:@selector(status) name:SDLinkChanged object:nil];
    [nc addObserver:self selector:@selector(failed:) name:AVCaptureSessionRuntimeErrorNotification object:_session];
    [self status];
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _visible = YES;
    [self activate];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    _visible = NO;
    [self suspendScanner];
}
- (AVAudioPlayer *)loadCue:(NSString *)name {
    NSURL *url = [[NSBundle mainBundle] URLForResource:name withExtension:@"wav"];
    if (!url) return nil;
    AVAudioPlayer *cue = [[AVAudioPlayer alloc] initWithContentsOfURL:url error:NULL];
    return [cue prepareToPlay] ? cue : nil;
}
- (void)prepareFeedback {
    if (![Prefs boolForKey:@"beep"]) return;
    if (![[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryAmbient error:NULL]) return;
    if (!_success) _success = [self loadCue:@"scan-success"];
    if (!_failure) _failure = [self loadCue:@"scan-failure"];
}
- (void)feedback:(BOOL)saved {
    if (!_visible || ![Prefs boolForKey:@"beep"] ||
        [UIApplication sharedApplication].applicationState != UIApplicationStateActive) return;
    // A rapid second scan restarts its cue immediately, even during the first decay.
    [_success pause];
    [_failure pause];
    AVAudioPlayer *cue = saved ? _success : _failure;
    cue.currentTime = 0;
    [cue play];
}
- (void)suspendScanner {
    [_success stop];
    [_failure stop];
    BOOL audio = _success || _failure || _player;
    _success = _failure = nil;
    [self stop];
    if (audio) [[AVAudioSession sharedInstance] setActive:NO error:NULL];
}
- (void)status {
    _state.text = [NSString stringWithFormat:@"●  %@", App.link.status ?: @"Offline"];
    _state.textColor = App.link.ready ? [UIColor colorWithRed:0.52 green:1 blue:0.6 alpha:1] : [UIColor whiteColor];
    _count.text = [NSString stringWithFormat:@"%@   •   %lu this session",
        _triggerMode ? @"Trigger" : [Prefs boolForKey:@"continuous"] ? @"Continuous" : @"Single", (unsigned long)App.history.count];
    NSString *title = _active ? @"Pause scanning" : @"Start scanning";
    if (_active && _triggerMode) title = _gate.expires ? @"Scanning…  Tap to cancel" : @"Scan once   •   + / −";
    [_trigger setTitle:title forState:UIControlStateNormal];
    _torch.enabled = _active && _camera.hasTorch;
    _torch.title = _lit ? @"Light off" : @"Light";
}
- (void)reset {
    [App.history newSession];
    _last.text = @"Ready";
    _details.text = @"New session • History retained";
    [self status];
}
- (BOOL)configure {
    if (_session.inputs.count) return YES;
    for (AVCaptureDevice *device in [AVCaptureDevice devicesWithMediaType:AVMediaTypeVideo])
        if (device.position == AVCaptureDevicePositionBack) _camera = device;
    if (!_camera) return NO;
    AVCaptureDeviceInput *input = [AVCaptureDeviceInput deviceInputWithDevice:_camera error:NULL];
    if (!input || ![_session canAddInput:input]) return NO;
    [_session addInput:input];
    if ([_session canSetSessionPreset:AVCaptureSessionPreset640x480])
        _session.sessionPreset = AVCaptureSessionPreset640x480;
    AVCaptureVideoDataOutput *output = [AVCaptureVideoDataOutput new];
    output.alwaysDiscardsLateVideoFrames = YES;
    output.videoSettings = @{(id)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)};
    [output setSampleBufferDelegate:self queue:_work];
    if (![_session canAddOutput:output]) { [_session removeInput:input]; return NO; }
    [_session addOutput:output];
    AVCaptureConnection *video = [output connectionWithMediaType:AVMediaTypeVideo];
    if (video.isVideoOrientationSupported) video.videoOrientation = AVCaptureVideoOrientationLandscapeRight;
    if (video.isVideoMinFrameDurationSupported) video.videoMinFrameDuration = CMTimeMake(1,15);
    if (_preview.connection.isVideoOrientationSupported) _preview.connection.videoOrientation = AVCaptureVideoOrientationPortrait;
    if ([_camera lockForConfiguration:NULL]) {
        if ([_camera isFocusModeSupported:AVCaptureFocusModeContinuousAutoFocus])
            _camera.focusMode = AVCaptureFocusModeContinuousAutoFocus;
        [_camera unlockForConfiguration];
    }
    return YES;
}
- (void)listenForVolume {
    AVAudioSession *audio = [AVAudioSession sharedInstance];
    if (![audio setCategory:AVAudioSessionCategoryAmbient error:NULL] || ![audio setActive:YES error:NULL]) {
        _details.text = @"Audio unavailable • Tap to scan";
        return;
    }
    _player = [MPMusicPlayerController applicationMusicPlayer];
    _baseline = _player.volume;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(volumeChanged:)
        name:MPMusicPlayerControllerVolumeDidChangeNotification object:_player];
    [_player beginGeneratingPlaybackNotifications];
}
- (void)volumeChanged:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self->_active || !self->_visible || !self->_player || note.object != self->_player ||
            [UIApplication sharedApplication].applicationState != UIApplicationStateActive) return;
        float change = fabsf(self->_player.volume - self->_baseline);
        if (change < 0.001f) return; // Notification from restoring the previous step.
        if (change > 0.1f) { self->_baseline = self->_player.volume; return; }
        self->_player.volume = self->_baseline;
        [self armOnce:YES];
    });
}
- (void)endWindow {
    SDDisarm(&_gate);
    dispatch_async(_work, ^{ self->_decodeUntil = 0; });
    [self status];
}
- (void)armOnce:(BOOL)volume {
    if (!_triggerMode || !_active || !SDPress(&_gate, CACurrentMediaTime(), volume)) return;
    unsigned ticket = _gate.ticket;
    double until = _gate.expires;
    dispatch_async(_work, ^{ self->_decodeTicket = ticket; self->_decodeUntil = until; });
    [self status];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (ticket != self->_gate.ticket) return;
        [self endWindow];
        [self feedback:NO];
        self->_details.text = @"No new scan • Press + or − to retry";
    });
}
- (void)activate {
    BOOL mode = [Prefs boolForKey:@"volumeTrigger"];
    if (_triggerMode != mode) _paused = NO;
    _triggerMode = mode;
    if (_active || _paused || !_visible || !App.history ||
        [UIApplication sharedApplication].applicationState != UIApplicationStateActive) return;
    [self prepareFeedback];
    if (![self configure]) { [self feedback:NO]; _details.text = @"Rear camera unavailable • Tap to retry"; [self status]; return; }
    _active = YES;
    if (_triggerMode) [self listenForVolume];
    BOOL waitForPress = _triggerMode;
    _generation++;
    unsigned token = _generation;
    NSArray *formats = [Prefs arrayForKey:@"formats"];
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    dispatch_async(_work, ^{
        self->_readerGeneration = token;
        self->_decodeUntil = waitForPress ? 0 : DBL_MAX;
        self->_decoder = [[SDDecoder alloc] initWithFormats:formats];
        [self->_session startRunning];
        if (!self->_session.running) dispatch_async(dispatch_get_main_queue(), ^{
            if (self->_generation == token) [self failed:nil];
        });
    });
    [self status];
}
- (void)failed:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self->_active) return;
        [self stop];
        [self feedback:NO];
        self->_details.text = @"Camera interrupted • Tap to retry";
    });
}
- (void)toggle {
    if (_triggerMode) {
        if (!_active) [self activate];
        if (_gate.expires) [self endWindow]; else [self armOnce:NO];
        return;
    }
    _paused = _active;
    if (_active) [self stop]; else [self activate];
}
- (void)stop {
    _active = NO;
    SDDisarm(&_gate);
    if (_player) {
        [[NSNotificationCenter defaultCenter] removeObserver:self name:MPMusicPlayerControllerVolumeDidChangeNotification object:_player];
        [_player endGeneratingPlaybackNotifications];
        _player = nil;
        if (!_success && !_failure) [[AVAudioSession sharedInstance] setActive:NO error:NULL];
    }
    _generation++;
    [UIApplication sharedApplication].idleTimerDisabled = NO;
    if (_lit) [self torch];
    dispatch_async(_work, ^{ [self->_session stopRunning]; self->_decoder = nil; });
    [self status];
}
- (void)torch {
    AVCaptureTorchMode mode = _lit ? AVCaptureTorchModeOff : AVCaptureTorchModeOn;
    if ([_camera isTorchModeSupported:mode] && [_camera lockForConfiguration:NULL]) {
        _camera.torchMode = mode;
        [_camera unlockForConfiguration];
        _lit = !_lit;
    }
    [self status];
}
- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sample fromConnection:(AVCaptureConnection *)connection {
    @autoreleasepool {
        double now = CACurrentMediaTime();
        if (!_decoder || now >= _decodeUntil || now - _previous < 0.125) return;
        _previous = now;
        CVPixelBufferRef buffer = CMSampleBufferGetImageBuffer(sample);
        if (!buffer || !CVPixelBufferIsPlanar(buffer) || CVPixelBufferLockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly)) return;
        const unsigned char *src = CVPixelBufferGetBaseAddressOfPlane(buffer,0);
        int width = (int)CVPixelBufferGetHeightOfPlane(buffer,0);
        int length = (int)CVPixelBufferGetWidthOfPlane(buffer,0);
        int stride = (int)CVPixelBufferGetBytesPerRowOfPlane(buffer,0);
        int height = MIN(length, width * 17 / 32);
        if (!_pixels || _pixels.length != (NSUInteger)(width*height))
            _pixels = [NSMutableData dataWithLength:width*height];
        // Rear sensor is landscape. Rotate only the central strip clockwise.
        unsigned char *dest = _pixels.mutableBytes;
        for (int y=0; y<height; y++)
            for (int x=0; x<width; x++)
                dest[y*width+x] = src[(width-1-x)*stride + (length-height)/2 + y];
        CVPixelBufferUnlockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly);
        @try {
            NSDictionary *result = [_decoder decodeLuma:dest width:width height:height stride:width];
            if (result) {
                unsigned token = _readerGeneration, ticket = _decodeTicket;
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (self->_active && token == self->_generation &&
                        (!self->_triggerMode || SDArmed(&self->_gate, ticket, CACurrentMediaTime())))
                        [self found:result];
                });
            }
        } @catch (NSException *exception) {
            // Malformed symbols can raise in legacy ZXing. Drop only this frame.
        }
    }
}
- (void)found:(NSDictionary *)result {
    NSDictionary *entry = [App.history accept:result at:CACurrentMediaTime() cooldown:[Prefs doubleForKey:@"cooldown"]
                                    duplicate:[Prefs doubleForKey:@"duplicate"]];
    if (!entry) {
        if (App.history.failed) { [self stop]; [self feedback:NO]; _details.text = @"Scan not saved • Check disk space"; }
        return;
    }
    if (_triggerMode) [self endWindow];
    _last.text = entry[@"value"];
    _details.text = [NSString stringWithFormat:@"%@   •   %@", entry[@"format"], [App.link send:entry]];
    [self feedback:YES];
    if ([Prefs boolForKey:@"vibrate"]) AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
    if (!_triggerMode && ![Prefs boolForKey:@"continuous"]) [self toggle];
    [self status];
}
@end
