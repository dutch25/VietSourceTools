#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <Network/Network.h>
#import <objc/message.h>
#import "AmbientAudioSynth.h"
#import "VieNeuEngine.h"

@interface VSOverlayWindow : UIWindow
@property (nonatomic, weak) UIView *floatingBtn;
@property (nonatomic, weak) UIView *miniPlayer;
@end

@implementation VSOverlayWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    if (self.rootViewController.presentedViewController != nil) {
        return hit;
    }
    if (self.miniPlayer && !self.miniPlayer.hidden && [hit isDescendantOfView:self.miniPlayer]) {
        return hit;
    }
    if (self.floatingBtn && !self.floatingBtn.hidden && [hit isDescendantOfView:self.floatingBtn]) {
        return hit;
    }
    return nil;
}
@end

@interface VSToolsManager : NSObject <AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate>
@property (nonatomic, strong) VSOverlayWindow *overlayWindow;
@property (nonatomic, strong) UIButton *floatingBtn;

// Mini Player UI
@property (nonatomic, strong) UIView *miniPlayer;
@property (nonatomic, strong) UIView *readerHighlightView;
@property (nonatomic, strong) NSMutableArray<UIView *> *highlightPillViews;
@property (nonatomic, strong) NSMutableArray<UIView *> *highlightProgressViews;
@property (nonatomic, strong) NSArray<NSValue *> *highlightLineRects;
@property (nonatomic, strong) NSTimer *highlightSweepTimer;
@property (nonatomic, strong) NSDate *chunkSpeakStartTime;
@property (nonatomic, assign) NSTimeInterval chunkEstimatedDuration;
@property (nonatomic, strong) UIView *statusDot;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *snippetLabel;
@property (nonatomic, strong) UIButton *playPauseBtn;
@property (nonatomic, strong) UIButton *speedBtn;
@property (nonatomic, strong) UIButton *voiceBtn;
@property (nonatomic, strong) UIButton *autoBtn;
@property (nonatomic, strong) UIButton *sleepBtn;
@property (nonatomic, strong) UIButton *expandBtn;
@property (nonatomic, strong) UIView *expandedPanel;
@property (nonatomic, strong) UIButton *scrollBtn;
@property (nonatomic, strong) UIButton *bgThemeBtn;
@property (nonatomic, strong) UIButton *netBtn;
@property (nonatomic, strong) UIButton *langBtn;
@property (nonatomic, strong) UILabel *pitchLabel;
@property (nonatomic, strong) UISlider *pitchSlider;
@property (nonatomic, strong) UILabel *extraLabel;
@property (nonatomic, strong) UISlider *extraSlider;
@property (nonatomic, strong) UISlider *volumeSlider;
@property (nonatomic, assign) BOOL isExpanded;
@property (nonatomic, assign) BOOL isMinimized;
@property (nonatomic, assign) CGPoint pageStartScrollOffset;
@property (nonatomic, assign) BOOL hasPageStartScrollOffset;

// TTS Engines & Voices
@property (nonatomic, strong) AVSpeechSynthesizer *synthesizer;
@property (nonatomic, strong) AVAudioPlayer *audioPlayer;
@property (nonatomic, strong) AVAudioEngine *ttsEngine;
@property (nonatomic, strong) AVAudioPlayerNode *ttsPlayerNode;
@property (nonatomic, strong) AVAudioUnitTimePitch *ttsPitchNode;
@property (nonatomic, strong) AVAudioFile *curAudioFile;
@property (nonatomic, assign) NSTimeInterval curAudioDuration;
@property (nonatomic, strong) NSDate *curAudioStartDate;
@property (nonatomic, assign) NSTimeInterval curAudioPausedOffset;
@property (nonatomic, assign) NSUInteger enginePlaySerial;
@property (nonatomic, strong) AVAudioPlayer *keepAlivePlayer;
@property (nonatomic, strong) AVPlayer *customBgPlayer;
@property (nonatomic, assign) NSInteger bgTheme; // 0=Off, 1=Rain, 2=Ancient, 3=Piano, 4=Ocean, 5=Fire, 6=CustomURL
@property (nonatomic, assign) float rainVolume;
@property (nonatomic, assign) BOOL highlightEnabled;
@property (nonatomic, assign) BOOL autoScrollEnabled;
@property (nonatomic, assign) float scrollSpeed; // px/sec
@property (nonatomic, strong) CADisplayLink *scrollLink;
@property (nonatomic, weak) UIScrollView *cachedScrollView;
@property (nonatomic, assign) CFTimeInterval lastScrollTs;
@property (nonatomic, assign) BOOL isInBackground;
@property (nonatomic, assign) BOOL remoteConfigured;
@property (nonatomic, assign) BOOL keepScreenOn;
@property (nonatomic, assign) BOOL fallbackToOfflineEnabled;
@property (nonatomic, strong) NSDate *listenSessionStart;
@property (nonatomic, assign) NSTimeInterval listenAccumulatedSec;
@property (nonatomic, assign) NSInteger pagesReadCount;
@property (nonatomic, strong) NSTimer *listenUiTimer;
@property (nonatomic, strong) NSURLSession *ttsSession;
@property (nonatomic, strong) NSMutableSet<NSURLSessionTask *> *activeTasks;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSData *> *audioCache;
@property (nonatomic, strong) NSMutableArray<NSString *> *chunks;
@property (nonatomic, assign) NSInteger currentChunk;
@property (nonatomic, copy) NSString *selectedVoiceId;
@property (nonatomic, copy) NSString *selectedVoiceTitle;
@property (nonatomic, copy) NSString *ttsLang; // @"vi" or @"en"
@property (nonatomic, copy) NSString *uiLang;  // @"vi" or @"en"
@property (nonatomic, assign) BOOL autoTurnPage;
@property (nonatomic, copy) NSString *lastPageSignature;
@property (nonatomic, strong) NSMutableSet<NSString *> *visitedPageSignatures;
@property (nonatomic, strong) NSArray<NSString *> *lastSpokenTail;
@property (nonatomic, assign) BOOL isPlaying;
@property (nonatomic, assign) BOOL isPaused;
@property (nonatomic, assign) float speedMultiplier; // 1.0, 1.25, 1.5
@property (nonatomic, assign) float pitchMultiplier; // 0.80 .. 1.20
@property (nonatomic, assign) float ttsVolume;       // 0.0 .. 1.0
@property (nonatomic, assign) NSInteger netMode;     // 0=WiFiOnly(4G->Offline), 1=AlwaysOnline, 2=OfflineOnly
@property (nonatomic, assign) BOOL isOnCellular;
@property (nonatomic, assign) NSInteger sleepMinutes; // 0=Off, 15, 30, 45, 60, -1=EndOfPage
@property (nonatomic, strong) NSDate *sleepEndDate;
@property (nonatomic, strong) NSTimer *sleepCheckTimer;
@property (nonatomic, assign) NSUInteger sessionToken;
@property (nonatomic, assign) BOOL installed;

+ (instancetype)shared;
- (void)installIfNeeded;
- (void)bringToFrontIfNeeded;
@end

@implementation VSToolsManager

+ (instancetype)shared {
    static VSToolsManager *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[VSToolsManager alloc] init];
        float savedSpd = [[NSUserDefaults standardUserDefaults] floatForKey:@"VSToolsSpeed"];
        inst.speedMultiplier = (savedSpd >= 1.0f && savedSpd <= 3.0f) ? savedSpd : 1.5f;
        inst.pitchMultiplier = 1.0f;
        inst.ttsVolume = 1.0f;
        inst.rainVolume = [[NSUserDefaults standardUserDefaults] objectForKey:@"VSToolsBgVol"]
            ? [[NSUserDefaults standardUserDefaults] floatForKey:@"VSToolsBgVol"]
            : 0.22f;
        NSInteger savedBg = [[NSUserDefaults standardUserDefaults] integerForKey:@"VSToolsBgTheme"];
        inst.bgTheme = (savedBg >= 0 && savedBg <= 20) ? savedBg : 0;
        inst.scrollSpeed = 36.0f;
        NSString *savedVid = [[NSUserDefaults standardUserDefaults] stringForKey:@"VSToolsVoiceId"];
        inst.selectedVoiceId = savedVid ?: @"google_vi";
        inst.selectedVoiceTitle = [[NSUserDefaults standardUserDefaults] stringForKey:@"VSToolsVoiceTitle"] ?: @"Chị Google (Chuẩn)";
        inst.ttsLang = [[NSUserDefaults standardUserDefaults] stringForKey:@"VSToolsLang"] ?: @"vi";
        inst.uiLang = [[NSUserDefaults standardUserDefaults] stringForKey:@"VSToolsUILang"] ?: @"vi";
        inst.netMode = [[NSUserDefaults standardUserDefaults] integerForKey:@"VSToolsNetMode"]; // default 0: WiFi Online / 4G Offline
        id kso = [[NSUserDefaults standardUserDefaults] objectForKey:@"VSToolsKeepScreenOn"];
        inst.keepScreenOn = kso ? [kso boolValue] : YES; // default YES while TTS is active
        id hlPref = [[NSUserDefaults standardUserDefaults] objectForKey:@"VSToolsHighlightEnabled"];
        inst.highlightEnabled = hlPref ? [hlPref boolValue] : YES;
        id fbPref = [[NSUserDefaults standardUserDefaults] objectForKey:@"VSToolsFallbackOffline"];
        inst.fallbackToOfflineEnabled = fbPref ? [fbPref boolValue] : YES; // default ON
        inst.autoTurnPage = YES;
        inst.chunks = [NSMutableArray array];
        inst.audioCache = [NSMutableDictionary dictionary];
        inst.activeTasks = [NSMutableSet set];
        inst.visitedPageSignatures = [NSMutableSet set];

        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            inst.isInBackground = YES;
            [inst.statusDot.layer removeAnimationForKey:@"pulse"];
            inst.scrollLink.paused = YES;
        }];
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationWillEnterForegroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            inst.isInBackground = NO;
            if (inst.autoScrollEnabled && inst.scrollLink) {
                inst.lastScrollTs = 0;
                inst.scrollLink.paused = NO;
            }
        }];
        [[NSNotificationCenter defaultCenter] addObserverForName:AVAudioSessionInterruptionNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            NSInteger type = [n.userInfo[AVAudioSessionInterruptionTypeKey] integerValue];
            if (type == AVAudioSessionInterruptionTypeBegan) {
                if (inst.isPlaying && !inst.isPaused) {
                    if (inst.audioPlayer.isPlaying) [inst.audioPlayer pause];
                    if (inst.synthesizer.isSpeaking) [inst.synthesizer pauseSpeakingAtBoundary:AVSpeechBoundaryWord];
                }
            } else if (type == AVAudioSessionInterruptionTypeEnded) {
                NSUInteger opts = [n.userInfo[AVAudioSessionInterruptionOptionKey] unsignedIntegerValue];
                if (inst.isPlaying && !inst.isPaused && (opts & AVAudioSessionInterruptionOptionShouldResume)) {
                    [[AVAudioSession sharedInstance] setActive:YES error:nil];
                    if (inst.audioPlayer) [inst.audioPlayer play];
                    else if (inst.synthesizer.isPaused) [inst.synthesizer continueSpeaking];
                }
            }
        }];

        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.URLCache = nil;
        cfg.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
        cfg.timeoutIntervalForRequest = 10.0;
        cfg.HTTPMaximumConnectionsPerHost = 2;
        inst.ttsSession = [NSURLSession sessionWithConfiguration:cfg];

        [inst startNetworkMonitor];
    });
    return inst;
}

- (void)startNetworkMonitor {
    nw_path_monitor_t monitor = nw_path_monitor_create();
    nw_path_monitor_set_queue(monitor, dispatch_get_main_queue());
    __weak typeof(self) weakSelf = self;
    nw_path_monitor_set_update_handler(monitor, ^(nw_path_t path) {
        BOOL hasWifi = nw_path_uses_interface_type(path, nw_interface_type_wifi) ||
                       nw_path_uses_interface_type(path, nw_interface_type_wired);
        BOOL hasCell = nw_path_uses_interface_type(path, nw_interface_type_cellular);
        weakSelf.isOnCellular = (hasCell && !hasWifi);
    });
    nw_path_monitor_start(monitor);
}

- (UIWindowScene *)activeWindowScene {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            return (UIWindowScene *)scene;
        }
    }
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            return (UIWindowScene *)scene;
        }
    }
    return nil;
}

- (void)installIfNeeded {
    if (self.installed) {
        [self bringToFrontIfNeeded];
        return;
    }
    UIWindowScene *ws = [self activeWindowScene];
    if (!ws) return;
    self.installed = YES;

    VSOverlayWindow *ov = [[VSOverlayWindow alloc] initWithWindowScene:ws];
    ov.frame = ws.coordinateSpace.bounds;
    ov.windowLevel = UIWindowLevelAlert + 100;
    ov.backgroundColor = [UIColor clearColor];
    ov.opaque = NO;

    UIViewController *rootVC = [[UIViewController alloc] init];
    rootVC.view.backgroundColor = [UIColor clearColor];
    ov.rootViewController = rootVC;
    ov.hidden = NO;

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = CGRectMake(ov.bounds.size.width - 54, ov.bounds.size.height - 150, 42, 42);
    btn.layer.cornerRadius = 21;
    btn.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.88];
    btn.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.45].CGColor;
    btn.layer.borderWidth = 1.0;
    [btn setTitle:@"VS" forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    btn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin;

    [btn addTarget:self action:@selector(showMenu) forControlEvents:UIControlEventTouchUpInside];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleDragBtn:)];
    [btn addGestureRecognizer:pan];

    [rootVC.view addSubview:btn];
    ov.floatingBtn = btn;

    [self buildMiniPlayerInView:rootVC.view bounds:ov.bounds];
    ov.miniPlayer = self.miniPlayer;

    UIView *hl = [[UIView alloc] initWithFrame:CGRectZero];
    hl.backgroundColor = [UIColor clearColor];
    hl.clipsToBounds = NO;
    hl.userInteractionEnabled = NO;
    hl.hidden = YES;
    [rootVC.view insertSubview:hl belowSubview:self.miniPlayer];
    self.readerHighlightView = hl;
    self.highlightPillViews = [NSMutableArray array];
    self.highlightProgressViews = [NSMutableArray array];

    self.overlayWindow = ov;
    self.floatingBtn = btn;
    [self attachToggleGestureToAppWindows];
}

- (void)buildMiniPlayerInView:(UIView *)container bounds:(CGRect)bounds {
    CGFloat w = MIN(342.0, bounds.size.width - 18.0);
    CGFloat h = 132.0;
    CGFloat x = (bounds.size.width - w) / 2.0;
    CGFloat y = bounds.size.height - h - 42.0;

    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(x, y, w, h)];
    card.backgroundColor = [[UIColor colorWithRed:0.09 green:0.10 blue:0.13 alpha:1.0] colorWithAlphaComponent:0.94];
    card.layer.cornerRadius = 16.0;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.14].CGColor;
    card.layer.shadowColor = [UIColor blackColor].CGColor;
    card.layer.shadowOpacity = 0.45;
    card.layer.shadowRadius = 12.0;
    card.layer.shadowOffset = CGSizeMake(0, 4);
    card.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin;
    card.hidden = YES;

    UIPanGestureRecognizer *drag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleDragPlayer:)];
    [card addGestureRecognizer:drag];

    // Top status bar
    UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(14, 14, 8, 8)];
    dot.layer.cornerRadius = 4;
    dot.backgroundColor = [UIColor systemGreenColor];
    [card addSubview:dot];
    self.statusDot = dot;

    UILabel *st = [[UILabel alloc] initWithFrame:CGRectMake(26, 9, w - 114, 18)];
    st.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    st.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
    st.adjustsFontSizeToFitWidth = YES;
    st.minimumScaleFactor = 0.68;
    st.lineBreakMode = NSLineBreakByTruncatingTail;
    st.text = [self.ttsLang isEqualToString:@"en"] ? @"TTS Ready" : @"TTS Sẵn Sàng";
    [card addSubview:st];
    self.statusLabel = st;

    UIButton *minBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    minBtn.frame = CGRectMake(w - 84, 6, 24, 24);
    [minBtn setTitle:@"—" forState:UIControlStateNormal];
    [minBtn setTitleColor:[UIColor colorWithWhite:0.82 alpha:1.0] forState:UIControlStateNormal];
    minBtn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    [minBtn addTarget:self action:@selector(minimizePlayerTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:minBtn];

    UIButton *expBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    expBtn.frame = CGRectMake(w - 58, 6, 24, 24);
    [expBtn setTitle:@"⤢" forState:UIControlStateNormal];
    [expBtn setTitleColor:[UIColor colorWithWhite:0.82 alpha:1.0] forState:UIControlStateNormal];
    expBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
    [expBtn addTarget:self action:@selector(toggleExpandPlayerTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:expBtn];
    self.expandBtn = expBtn;

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(w - 32, 6, 24, 24);
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor colorWithWhite:0.7 alpha:1.0] forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
    [closeBtn addTarget:self action:@selector(stopAndHidePlayer) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:closeBtn];

    // Current reading text indicator
    UILabel *snip = [[UILabel alloc] initWithFrame:CGRectMake(14, 29, w - 28, 34)];
    snip.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    snip.textColor = [UIColor whiteColor];
    snip.numberOfLines = 2;
    snip.lineBreakMode = NSLineBreakByTruncatingTail;
    snip.text = @"Đang chuẩn bị nội dung...";
    [card addSubview:snip];
    self.snippetLabel = snip;

    // Controls row
    CGFloat ctrlY = 67.0;
    UIButton *prevBtn = [self makePillButton:@"⏮" frame:CGRectMake(10, ctrlY, 28, 28) action:@selector(prevChunkTapped)];
    UIButton *playBtn = [self makePillButton:@"⏸" frame:CGRectMake(41, ctrlY, 32, 28) action:@selector(togglePlayPauseTapped)];
    UIButton *nextBtn = [self makePillButton:@"⏭" frame:CGRectMake(76, ctrlY, 28, 28) action:@selector(nextChunkTapped)];
    UIButton *spdBtn  = [self makePillButton:[NSString stringWithFormat:@"%.2gx", self.speedMultiplier] frame:CGRectMake(107, ctrlY, 40, 28) action:@selector(cycleSpeedTapped)];
    UIButton *autoB   = [self makePillButton:@"Auto" frame:CGRectMake(150, ctrlY, 40, 28) action:@selector(toggleAutoNextTapped)];
    UIButton *slpBtn  = [self makePillButton:@"⏱" frame:CGRectMake(193, ctrlY, 46, 28) action:@selector(cycleSleepTimerTapped)];
    UIButton *vBtn    = [self makePillButton:([self.ttsLang isEqualToString:@"en"] ? @"Voice ▾" : @"Giọng ▾") frame:CGRectMake(242, ctrlY, w - 252, 28) action:@selector(showVoiceDropdownTapped)];

    [card addSubview:prevBtn];
    [card addSubview:playBtn];
    [card addSubview:nextBtn];
    [card addSubview:spdBtn];
    [card addSubview:autoB];
    [card addSubview:slpBtn];
    [card addSubview:vBtn];

    self.playPauseBtn = playBtn;
    self.speedBtn = spdBtn;
    self.autoBtn = autoB;
    self.sleepBtn = slpBtn;
    self.voiceBtn = vBtn;

    // Volume bar row
    UILabel *volIcon = [[UILabel alloc] initWithFrame:CGRectMake(14, 100, 22, 22)];
    volIcon.text = @"🔊";
    volIcon.font = [UIFont systemFontOfSize:13];
    [card addSubview:volIcon];

    UISlider *slider = [[UISlider alloc] initWithFrame:CGRectMake(40, 99, w - 54, 24)];
    slider.minimumValue = 0.0f;
    slider.maximumValue = 1.0f;
    slider.value = self.ttsVolume;
    slider.minimumTrackTintColor = [UIColor systemRedColor];
    slider.maximumTrackTintColor = [UIColor colorWithWhite:0.35 alpha:1.0];
    [slider addTarget:self action:@selector(volumeChanged:) forControlEvents:UIControlEventValueChanged];
    [card addSubview:slider];
    self.volumeSlider = slider;

    // Expandable panel (hidden in compact mode)
    UIView *exp = [[UIView alloc] initWithFrame:CGRectMake(0, 132, w, 108)];
    exp.hidden = YES;
    exp.alpha = 0.0;

    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(12, 0, w - 24, 0.5)];
    sep.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
    [exp addSubview:sep];

    CGFloat bw = (w - 35.0) / 4.0;
    UIButton *sBtn = [self makePillButton:([self isEnglishUI] ? @"📜 Scroll" : @"📜 Cuộn") frame:CGRectMake(10, 8, bw, 30) action:@selector(toggleAutoScrollTapped)];
    UIButton *rBtn = [self makePillButton:([self isEnglishUI] ? @"🎵 Music" : @"🎵 Nhạc") frame:CGRectMake(15 + bw, 8, bw, 30) action:@selector(showBgThemeSheet)];
    NSString *netTitle = (self.netMode == 0) ? @"📡 WiFi" : (self.netMode == 1) ? @"📡 4G" : @"📡 Off";
    UIButton *nBtn = [self makePillButton:netTitle frame:CGRectMake(20 + bw * 2, 8, bw, 30) action:@selector(cycleNetModeTapped)];
    NSString *lgTitle = [self.ttsLang isEqualToString:@"en"] ? @"🌐 EN" : @"🌐 VI";
    UIButton *lBtn = [self makePillButton:lgTitle frame:CGRectMake(25 + bw * 3, 8, bw, 30) action:@selector(toggleLangTapped)];
    [exp addSubview:sBtn];
    [exp addSubview:rBtn];
    [exp addSubview:nBtn];
    [exp addSubview:lBtn];
    self.scrollBtn = sBtn;
    self.bgThemeBtn = rBtn;
    self.netBtn = nBtn;
    self.langBtn = lBtn;

    UILabel *pLbl = [[UILabel alloc] initWithFrame:CGRectMake(12, 46, 98, 20)];
    pLbl.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    pLbl.textColor = [UIColor colorWithWhite:0.84 alpha:1.0];
    pLbl.text = @"🎵 Cao độ: 1.00x";
    [exp addSubview:pLbl];
    self.pitchLabel = pLbl;

    UISlider *pSl = [[UISlider alloc] initWithFrame:CGRectMake(114, 44, w - 128, 24)];
    pSl.minimumValue = 0.80f;
    pSl.maximumValue = 1.20f;
    pSl.value = self.pitchMultiplier;
    pSl.minimumTrackTintColor = [UIColor systemTealColor];
    pSl.maximumTrackTintColor = [UIColor colorWithWhite:0.35 alpha:1.0];
    [pSl addTarget:self action:@selector(pitchChanged:) forControlEvents:UIControlEventValueChanged];
    [exp addSubview:pSl];
    self.pitchSlider = pSl;

    UILabel *exLbl = [[UILabel alloc] initWithFrame:CGRectMake(12, 78, 98, 20)];
    exLbl.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    exLbl.textColor = [UIColor colorWithWhite:0.84 alpha:1.0];
    exLbl.text = @"📜 Cuộn: 36px/s";
    [exp addSubview:exLbl];
    self.extraLabel = exLbl;

    UISlider *exSl = [[UISlider alloc] initWithFrame:CGRectMake(114, 76, w - 128, 24)];
    exSl.minimumValue = 10.0f;
    exSl.maximumValue = 120.0f;
    exSl.value = self.scrollSpeed;
    exSl.minimumTrackTintColor = [UIColor systemOrangeColor];
    exSl.maximumTrackTintColor = [UIColor colorWithWhite:0.35 alpha:1.0];
    [exSl addTarget:self action:@selector(extraSliderChanged:) forControlEvents:UIControlEventValueChanged];
    [exp addSubview:exSl];
    self.extraSlider = exSl;

    [card addSubview:exp];
    self.expandedPanel = exp;

    [container addSubview:card];
    self.miniPlayer = card;
    [self syncBgThemeUI];
}

- (UIButton *)makePillButton:(NSString *)title frame:(CGRect)frame action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = frame;
    b.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.10];
    b.layer.cornerRadius = 8.0;
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.titleLabel.minimumScaleFactor = 0.72;
    b.contentEdgeInsets = UIEdgeInsetsMake(0, 3, 0, 3);
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)attachToggleGestureToAppWindows {
    UIWindowScene *ws = [self activeWindowScene];
    if (!ws) return;
    for (UIWindow *w in ws.windows) {
        if (w == self.overlayWindow) continue;
        BOOL already = NO;
        for (UIGestureRecognizer *gr in w.gestureRecognizers) {
            if ([gr.name isEqualToString:@"VSToggle3Tap"]) { already = YES; break; }
        }
        if (!already) {
            UITapGestureRecognizer *tripleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(toggleButton)];
            tripleTap.numberOfTouchesRequired = 3;
            tripleTap.cancelsTouchesInView = NO;
            tripleTap.name = @"VSToggle3Tap";
            [w addGestureRecognizer:tripleTap];

            UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPressRead:)];
            lp.minimumPressDuration = 0.42;
            lp.cancelsTouchesInView = NO;
            lp.name = @"VSLongPressRead";
            [w addGestureRecognizer:lp];
        }
    }
}

- (void)bringToFrontIfNeeded {
    if (!self.overlayWindow) return;
    UIWindowScene *ws = [self activeWindowScene];
    if (ws) {
        if (self.overlayWindow.windowScene != ws) {
            self.overlayWindow.windowScene = ws;
        }
        CGRect b = ws.coordinateSpace.bounds;
        if (!CGRectIsEmpty(b) && !CGRectEqualToRect(self.overlayWindow.frame, b)) {
            self.overlayWindow.frame = b;
        }
    }
    self.overlayWindow.windowLevel = UIWindowLevelAlert + 500;
    self.overlayWindow.hidden = NO;
    if (self.floatingBtn && self.floatingBtn.superview) {
        UIView *sv = self.floatingBtn.superview;
        [sv bringSubviewToFront:self.floatingBtn];
        CGPoint c = self.floatingBtn.center;
        c.x = MIN(MAX(26, c.x), MAX(26, sv.bounds.size.width - 26));
        c.y = MIN(MAX(60, c.y), MAX(60, sv.bounds.size.height - 60));
        self.floatingBtn.center = c;
    }
    [self attachToggleGestureToAppWindows];
}

- (void)handleDragBtn:(UIPanGestureRecognizer *)pan {
    UIView *superview = self.floatingBtn.superview;
    if (!superview) return;
    CGPoint delta = [pan translationInView:superview];
    CGPoint center = self.floatingBtn.center;
    center.x = MIN(MAX(26, center.x + delta.x), superview.bounds.size.width - 26);
    center.y = MIN(MAX(60, center.y + delta.y), superview.bounds.size.height - 60);
    self.floatingBtn.center = center;
    [pan setTranslation:CGPointZero inView:superview];
}

- (void)handleDragPlayer:(UIPanGestureRecognizer *)pan {
    UIView *superview = self.miniPlayer.superview;
    if (!superview) return;
    CGPoint delta = [pan translationInView:superview];
    CGPoint center = self.miniPlayer.center;
    CGFloat hw = self.miniPlayer.bounds.size.width * 0.5;
    CGFloat hh = self.miniPlayer.bounds.size.height * 0.5;
    center.x = MIN(MAX(hw + 6, center.x + delta.x), superview.bounds.size.width - hw - 6);
    center.y = MIN(MAX(hh + 44, center.y + delta.y), superview.bounds.size.height - hh - 20);
    self.miniPlayer.center = center;
    [pan setTranslation:CGPointZero inView:superview];
}

- (void)toggleButton {
    self.floatingBtn.hidden = !self.floatingBtn.hidden;
    [self bringToFrontIfNeeded];
}

#pragma mark - View Text Extraction

- (UIWindow *)appContentWindow {
    UIWindowScene *ws = [self activeWindowScene];
    if (!ws) return nil;
    for (UIWindow *w in ws.windows) {
        if (w != self.overlayWindow && !w.hidden && w.isKeyWindow) return w;
    }
    for (UIWindow *w in ws.windows) {
        if (w != self.overlayWindow && !w.hidden) return w;
    }
    return nil;
}

- (UIViewController *)topViewControllerFrom:(UIViewController *)root {
    if (!root) return nil;
    while (root.presentedViewController) {
        root = root.presentedViewController;
    }
    if ([root isKindOfClass:[UINavigationController class]]) {
        UIViewController *top = ((UINavigationController *)root).topViewController;
        return top ? [self topViewControllerFrom:top] : root;
    }
    if ([root isKindOfClass:[UITabBarController class]]) {
        UIViewController *sel = ((UITabBarController *)root).selectedViewController;
        return sel ? [self topViewControllerFrom:sel] : root;
    }
    return root;
}

- (void)collectTextFromView:(UIView *)view
                   inWindow:(UIWindow *)win
                   webViews:(NSMutableArray<WKWebView *> *)webViews
                     chunks:(NSMutableArray<NSString *> *)chunks
                       seen:(NSMutableSet<NSString *> *)seen
                      stats:(NSMutableDictionary<NSString *, NSNumber *> *)stats {
    if (view.hidden || view.alpha < 0.01) return;
    if ([view isKindOfClass:[UITabBar class]] ||
        [view isKindOfClass:[UINavigationBar class]] ||
        [view isKindOfClass:[UIToolbar class]] ||
        [view isKindOfClass:[UIControl class]] ||
        [view isKindOfClass:[UIPickerView class]] ||
        [view isKindOfClass:[UIVisualEffectView class]]) return;
    if (view.accessibilityTraits & UIAccessibilityTraitButton) return;

    CGRect screenRect = [view convertRect:view.bounds toView:win];
    if (!CGRectIsEmpty(screenRect) && !CGRectIntersectsRect(screenRect, win.bounds)) return;

    if ([view isKindOfClass:[WKWebView class]]) {
        [webViews addObject:(WKWebView *)view];
        stats[@"wv"] = @([stats[@"wv"] integerValue] + 1);
    } else if ([view isKindOfClass:[UITextView class]]) {
        stats[@"tv"] = @([stats[@"tv"] integerValue] + 1);
        UITextView *tv = (UITextView *)view;
        NSString *t = (tv.text.length > 0 ? tv.text : tv.attributedText.string);
        [self appendCandidateText:t minLen:2 toChunks:chunks seen:seen];
    } else if ([view isKindOfClass:[UILabel class]]) {
        stats[@"lbl"] = @([stats[@"lbl"] integerValue] + 1);
        UILabel *lbl = (UILabel *)view;
        NSString *t = (lbl.text.length > 0 ? lbl.text : lbl.attributedText.string);
        [self appendCandidateText:t minLen:2 toChunks:chunks seen:seen];
    } else {
        NSString *acc = view.accessibilityLabel;
        if (acc.length > 0) {
            stats[@"acc"] = @([stats[@"acc"] integerValue] + 1);
            [self appendCandidateText:acc minLen:18 toChunks:chunks seen:seen];
        }
        NSArray *elems = view.accessibilityElements;
        if ([elems isKindOfClass:[NSArray class]]) {
            for (id el in elems) {
                if ([el respondsToSelector:@selector(accessibilityTraits)] && ([el accessibilityTraits] & UIAccessibilityTraitButton)) continue;
                if ([el respondsToSelector:@selector(accessibilityLabel)]) {
                    NSString *elAcc = [el accessibilityLabel];
                    if (elAcc.length > 0) {
                        stats[@"acc"] = @([stats[@"acc"] integerValue] + 1);
                        [self appendCandidateText:elAcc minLen:2 toChunks:chunks seen:seen];
                    }
                }
            }
        }
    }

    for (UIView *sub in view.subviews) {
        [self collectTextFromView:sub inWindow:win webViews:webViews chunks:chunks seen:seen stats:stats];
    }
}

- (void)appendCandidateText:(NSString *)raw minLen:(NSUInteger)minLen toChunks:(NSMutableArray<NSString *> *)chunks seen:(NSMutableSet<NSString *> *)seen {
    if (![raw isKindOfClass:[NSString class]]) return;
    NSString *t = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (t.length < minLen) return;
    if ([t isEqualToString:@"VS"] || [t hasSuffix:@"%"]) return;
    if ([t hasPrefix:@"Vol. TBA"] || [t hasPrefix:@"Vol. "]) return;
    if ([chunks.lastObject isEqualToString:t]) return;
    if (t.length >= 40 && [seen containsObject:t]) return;
    [seen addObject:t];
    [chunks addObject:t];
}

- (void)extractVisibleTextWithCompletion:(void (^)(NSString * _Nullable text, NSString *debugInfo))completion {
    UIWindow *appWin = [self appContentWindow];
    if (!appWin) { completion(nil, @"No active appWindow"); return; }

    UIViewController *topVC = [self topViewControllerFrom:appWin.rootViewController];
    while (topVC.presentingViewController &&
           (topVC.modalPresentationStyle == UIModalPresentationPopover ||
            topVC.modalPresentationStyle == UIModalPresentationFormSheet ||
            topVC.modalPresentationStyle == UIModalPresentationPageSheet ||
            [topVC isKindOfClass:[UIAlertController class]])) {
        topVC = topVC.presentingViewController;
    }
    UIView *scanRoot = topVC.view ?: appWin;

    NSMutableArray<WKWebView *> *webViews = [NSMutableArray array];
    NSMutableArray<NSString *> *nativeChunks = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSNumber *> *stats = [NSMutableDictionary dictionary];

    [self collectTextFromView:scanRoot inWindow:appWin webViews:webViews chunks:nativeChunks seen:seen stats:stats];

    NSString *nativeJoined = [nativeChunks componentsJoinedByString:@"\n"];
    NSString *vcName = NSStringFromClass([topVC class]) ?: @"nil";
    NSString *dbg = [NSString stringWithFormat:@"VC=%@ WV=%@ TV=%@ LBL=%@ ACC=%@ len=%lu",
                     vcName, stats[@"wv"] ?: @0, stats[@"tv"] ?: @0, stats[@"lbl"] ?: @0, stats[@"acc"] ?: @0,
                     (unsigned long)nativeJoined.length];

    if (webViews.count > 0) {
        __block NSUInteger remaining = webViews.count;
        __block NSString *bestWebText = @"";
        for (WKWebView *wv in webViews.reverseObjectEnumerator) {
            [wv evaluateJavaScript:@"(document.body ? (document.body.innerText || document.body.textContent) : '') || (document.documentElement ? document.documentElement.textContent : '')"
                 completionHandler:^(id result, NSError *error) {
                if ([result isKindOfClass:[NSString class]]) {
                    NSString *s = [(NSString *)result stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                    if (s.length > bestWebText.length) bestWebText = s;
                }
                remaining--;
                if (remaining == 0) {
                    NSString *finalText = bestWebText.length > 20 ? bestWebText : (nativeJoined.length > 60 ? nativeJoined : nil);
                    completion(finalText, [NSString stringWithFormat:@"%@ webLen=%lu", dbg, (unsigned long)bestWebText.length]);
                }
            }];
        }
        return;
    }

    completion(nativeJoined.length > 60 ? nativeJoined : nil, dbg);
}

#pragma mark - Chunking & Dual TTS Playback

- (NSString *)cleanTextForTTS:(NSString *)rawLine {
    NSMutableString *s = [[rawLine stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] mutableCopy];
    if (s.length == 0) return @"";
    // Filter decorative dividers and navigation junk
    NSCharacterSet *punct = [NSCharacterSet characterSetWithCharactersInString:@"*-=~_•·[]() \t"];
    if ([s stringByTrimmingCharactersInSet:punct].length == 0) return @"";
    for (NSString *junk in @[@"[Chương trước]", @"[Chương sau]", @"Chương trước", @"Chương sau", @"Đọc tiếp"]) {
        if ([s caseInsensitiveCompare:junk] == NSOrderedSame) return @"";
    }
    // Pronunciation dictionary for smoother Vietnamese TTS
    NSDictionary<NSString *, NSString *> *dict = @{
        @"Lv.": @"Cấp ",
        @"LV.": @"Cấp ",
        @"HP": @"máu",
        @"MP": @"nội lực",
        @"EXP": @"kinh nghiệm",
        @" vs ": @" đấu với ",
        @"…": @", ",
        @"...": @", "
    };
    for (NSString *k in dict) {
        [s replaceOccurrencesOfString:k withString:dict[k] options:0 range:NSMakeRange(0, s.length)];
    }
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
}

- (void)buildChunksFromText:(NSString *)cleaned {
    [self.chunks removeAllObjects];
    [self.audioCache removeAllObjects];

    NSUInteger maxLen = ([self.selectedVoiceId hasPrefix:@"google_"]) ? 155 : 220;
    NSArray<NSString *> *lines = [cleaned componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    for (NSString *rawLine in lines) {
        NSString *line = [self cleanTextForTTS:rawLine];
        if (line.length == 0) continue;

        // Split paragraph into individual sentences for accurate sentence-by-sentence highlight & smooth TTS
        NSMutableArray<NSString *> *sentences = [NSMutableArray array];
        NSUInteger start = 0;
        for (NSUInteger i = 0; i < line.length; i++) {
            unichar ch = [line characterAtIndex:i];
            BOOL isEndPunct = (ch == '.' || ch == '!' || ch == '?' || ch == ';');
            if (isEndPunct && i + 1 < line.length) {
                unichar next = [line characterAtIndex:(i + 1)];
                if (next == ' ' || next == '"' || next == '\'') {
                    NSUInteger endIdx = (next == '"' || next == '\'') ? i + 2 : i + 1;
                    NSString *sent = [[line substringWithRange:NSMakeRange(start, endIdx - start)]
                                      stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                    if (sent.length > 0) [sentences addObject:sent];
                    start = endIdx;
                }
            }
        }
        if (start < line.length) {
            NSString *tail = [[line substringFromIndex:start] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (tail.length > 0) [sentences addObject:tail];
        }

        for (NSString *sent in sentences) {
            if (sent.length <= maxLen) {
                [self.chunks addObject:sent];
                continue;
            }
            NSArray<NSString *> *words = [sent componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            NSMutableString *buf = [NSMutableString string];
            for (NSString *w in words) {
                if (w.length == 0) continue;
                if (buf.length + w.length + 1 > maxLen && buf.length > 0) {
                    [self.chunks addObject:[buf copy]];
                    [buf setString:@""];
                }
                if (buf.length > 0) [buf appendString:@" "];
                [buf appendString:w];
            }
            if (buf.length > 0) [self.chunks addObject:[buf copy]];
        }
    }
}

- (void)showTapRippleAtPoint:(CGPoint)ptInOverlay {
    UIView *host = self.overlayWindow.rootViewController.view;
    if (!host) return;
    UIView *ring = [[UIView alloc] initWithFrame:CGRectMake(ptInOverlay.x - 14, ptInOverlay.y - 14, 28, 28)];
    ring.layer.cornerRadius = 14;
    ring.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.35];
    ring.layer.borderColor = [UIColor whiteColor].CGColor;
    ring.layer.borderWidth = 1.5;
    ring.userInteractionEnabled = NO;
    [host addSubview:ring];

    [UIView animateWithDuration:0.38 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        ring.transform = CGAffineTransformMakeScale(2.4, 2.4);
        ring.alpha = 0.0;
    } completion:^(BOOL finished) {
        [ring removeFromSuperview];
    }];
}

- (NSString *)sentenceSnippetInText:(NSString *)text aroundOffset:(NSUInteger)offset {
    if (text.length == 0) return nil;
    NSUInteger pos = MIN(offset, text.length - 1);
    NSUInteger start = 0;
    for (NSInteger i = (NSInteger)pos - 1; i >= 0; i--) {
        unichar ch = [text characterAtIndex:(NSUInteger)i];
        if (ch == '\n') { start = (NSUInteger)i + 1; break; }
        if ((ch == '.' || ch == '!' || ch == '?' || ch == ';') && (NSUInteger)(i + 1) < text.length) {
            unichar nxt = [text characterAtIndex:(NSUInteger)(i + 1)];
            if (nxt == ' ' || nxt == '\n' || nxt == '"' || nxt == '\'') {
                start = (NSUInteger)i + 1;
                break;
            }
        }
    }
    NSUInteger end = text.length;
    for (NSUInteger i = pos; i < text.length; i++) {
        unichar ch = [text characterAtIndex:i];
        if (ch == '\n') { end = i; break; }
        if ((ch == '.' || ch == '!' || ch == '?' || ch == ';')) {
            end = MIN(text.length, i + 1);
            break;
        }
    }
    if (end <= start) end = text.length;
    NSString *sub = [[text substringWithRange:NSMakeRange(start, end - start)]
                     stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return sub.length > 0 ? [self cleanTextForTTS:sub] : nil;
}

- (NSString *)tappedNativeTextAtPoint:(CGPoint)pt inView:(UIView *)root window:(UIWindow *)win {
    CGPoint ptInScreen = [win convertPoint:pt toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    UIView *hit = [root hitTest:[root convertPoint:pt fromView:win] withEvent:nil];
    for (UIView *v = hit; v && v != root.superview; v = v.superview) {
        if ([v isKindOfClass:[UITextView class]]) {
            UITextView *tv = (UITextView *)v;
            NSString *t = tv.text ?: tv.attributedText.string;
            if (t.length >= 2) {
                UITextPosition *tp = [tv closestPositionToPoint:[tv convertPoint:pt fromView:win]];
                NSUInteger off = tp ? (NSUInteger)MAX(0, [tv offsetFromPosition:tv.beginningOfDocument toPosition:tp]) : 0;
                NSString *sent = [self sentenceSnippetInText:t aroundOffset:off];
                if (sent.length >= 2) return sent;
            }
        } else if ([v isKindOfClass:[UILabel class]]) {
            NSString *t = [((UILabel *)v).text ?: ((UILabel *)v).attributedText.string stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (t.length >= 2) {
                CGPoint pLocal = [v convertPoint:pt fromView:win];
                CGFloat ratio = (v.bounds.size.height > 1) ? fmax(0.0, fmin(1.0, pLocal.y / v.bounds.size.height)) : 0.0;
                NSString *sent = [self sentenceSnippetInText:t aroundOffset:(NSUInteger)(ratio * t.length)];
                if (sent.length >= 2) return sent;
            }
        } else if ([v.accessibilityElements isKindOfClass:[NSArray class]] && v.accessibilityElements.count > 0) {
            id bestEl = nil;
            CGFloat bestDist = CGFLOAT_MAX;
            for (id el in v.accessibilityElements) {
                if (![el respondsToSelector:@selector(accessibilityLabel)] || ![el respondsToSelector:@selector(accessibilityFrame)]) continue;
                NSString *acc = [el accessibilityLabel];
                if (acc.length < 2) continue;
                CGRect fr = [el accessibilityFrame];
                if (CGRectIsEmpty(fr)) continue;
                if (CGRectContainsPoint(CGRectInset(fr, -8, -6), ptInScreen)) {
                    bestEl = el;
                    break;
                }
                CGFloat cy = CGRectGetMidY(fr);
                CGFloat dist = fabs(ptInScreen.y - cy);
                if (dist < bestDist) { bestDist = dist; bestEl = el; }
            }
            if (bestEl && (bestDist < 40.0 || CGRectContainsPoint(CGRectInset([bestEl accessibilityFrame], -8, -6), ptInScreen))) {
                NSString *acc = [bestEl accessibilityLabel];
                CGRect fr = [bestEl accessibilityFrame];
                CGFloat ratio = (fr.size.height > 1) ? fmax(0.0, fmin(1.0, (ptInScreen.y - fr.origin.y) / fr.size.height)) : 0.0;
                NSString *sent = [self sentenceSnippetInText:acc aroundOffset:(NSUInteger)(ratio * acc.length)];
                if (sent.length >= 2) return sent;
            }
        } else if (v.accessibilityLabel.length >= 2) {
            NSString *t = [v.accessibilityLabel stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            CGPoint pLocal = [v convertPoint:pt fromView:win];
            CGFloat ratio = (v.bounds.size.height > 1) ? fmax(0.0, fmin(1.0, pLocal.y / v.bounds.size.height)) : 0.0;
            NSString *sent = [self sentenceSnippetInText:t aroundOffset:(NSUInteger)(ratio * t.length)];
            if (sent.length >= 2) return sent;
        }
    }
    return nil;
}

- (void)handleLongPressRead:(UILongPressGestureRecognizer *)lp {
    if (lp.state != UIGestureRecognizerStateBegan) return;
    UIWindow *appWin = [self appContentWindow];
    if (!appWin) return;
    CGPoint ptInWin = [lp locationInView:appWin];
    CGPoint ptInOv = [self.overlayWindow convertPoint:ptInWin fromWindow:appWin];
    [self showTapRippleAtPoint:ptInOv];

    UIViewController *topVC = [self topViewControllerFrom:appWin.rootViewController];
    while (topVC.presentingViewController &&
           (topVC.modalPresentationStyle == UIModalPresentationPopover ||
            topVC.modalPresentationStyle == UIModalPresentationFormSheet ||
            topVC.modalPresentationStyle == UIModalPresentationPageSheet ||
            [topVC isKindOfClass:[UIAlertController class]])) {
        topVC = topVC.presentingViewController;
    }
    UIView *scanRoot = topVC.view ?: appWin;
    UIView *hit = [scanRoot hitTest:[scanRoot convertPoint:ptInWin fromView:appWin] withEvent:nil];

    // Check if user long-pressed inside a WKWebView
    WKWebView *hitWV = nil;
    for (UIView *v = hit; v; v = v.superview) {
        if ([v isKindOfClass:[WKWebView class]]) { hitWV = (WKWebView *)v; break; }
    }

    if (hitWV) {
        CGPoint ptInWV = [hitWV convertPoint:ptInWin fromView:appWin];
        NSString *js = [NSString stringWithFormat:
                        @"(function(){var r=document.caretRangeFromPoint?document.caretRangeFromPoint(%f,%f):null;"
                        "if(r&&r.startContainer&&r.startContainer.nodeType===3){"
                        "var t=r.startContainer.nodeValue||'',off=r.startOffset||0,s=0,e=t.length;"
                        "for(var i=off-1;i>=0;i--){var c=t[i];if(c==='\\n'||((c==='.'||c==='!'||c==='?'||c===';')&&i+1<t.length&&(t[i+1]===' '||t[i+1]==='\\n'))){s=i+1;break;}}"
                        "for(var j=off;j<t.length;j++){var c=t[j];if(c==='\\n'){e=j;break;}if(c==='.'||c==='!'||c==='?'||c===';'){e=j+1;break;}}"
                        "var out=t.slice(s,e).trim();if(out.length>=2)return out;}"
                        "var n=r?r.startContainer:document.elementFromPoint(%f,%f);"
                        "while(n&&n.nodeType!==1)n=n.parentElement;"
                        "return n?(n.innerText||n.textContent||''):'';})()",
                        ptInWV.x, ptInWV.y, ptInWV.x, ptInWV.y];
        [hitWV evaluateJavaScript:js completionHandler:^(id res, NSError *err) {
            NSString *target = [res isKindOfClass:[NSString class]] ? [(NSString *)res stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : nil;
            [self extractVisibleTextWithCompletion:^(NSString *text, NSString *debugInfo) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [self startTTSWithText:text jumpToSnippet:target debugInfo:debugInfo];
                });
            }];
        }];
        return;
    }

    NSString *nativeSnippet = [self tappedNativeTextAtPoint:ptInWin inView:scanRoot window:appWin];
    [self extractVisibleTextWithCompletion:^(NSString *text, NSString *debugInfo) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self startTTSWithText:text jumpToSnippet:nativeSnippet debugInfo:debugInfo];
        });
    }];
}

- (void)startTTSWithText:(NSString *)rawText debugInfo:(NSString *)debugInfo {
    [self startTTSWithText:rawText jumpToSnippet:nil debugInfo:debugInfo];
}

- (void)startTTSWithText:(NSString *)rawText jumpToSnippet:(NSString * _Nullable)snippet debugInfo:(NSString *)debugInfo {
    NSString *cleaned = [rawText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleaned.length == 0) {
        [self showToast:[NSString stringWithFormat:@"Hãy mở trang đọc truyện chữ trước khi bật TTS.\n(%@)", debugInfo ?: @""]];
        return;
    }

    [self stopInternalOnly];
    [self buildChunksFromText:cleaned];
    if (self.chunks.count == 0) return;

    NSInteger startIdx = 0;
    if (snippet.length >= 2) {
        NSString *needle = [snippet substringToIndex:MIN((NSUInteger)28, snippet.length)];
        BOOL matched = NO;
        for (NSInteger i = 0; i < (NSInteger)self.chunks.count; i++) {
            if ([self.chunks[i] rangeOfString:snippet options:NSCaseInsensitiveSearch].location != NSNotFound) {
                startIdx = i;
                matched = YES;
                break;
            }
        }
        if (!matched) {
            for (NSInteger i = 0; i < (NSInteger)self.chunks.count; i++) {
                if ([self.chunks[i] rangeOfString:needle options:NSCaseInsensitiveSearch].location != NSNotFound ||
                    [snippet rangeOfString:self.chunks[i] options:NSCaseInsensitiveSearch].location != NSNotFound) {
                    startIdx = i;
                    break;
                }
            }
        }
    } else if (self.lastSpokenTail.count > 0) {
        NSInteger matchedEnd = -1;
        NSInteger searchLimit = MIN((NSInteger)self.chunks.count, MAX((NSInteger)8, (NSInteger)llround((double)self.chunks.count * 0.65)));
        for (NSInteger t = (NSInteger)self.lastSpokenTail.count - 1; t >= 0 && matchedEnd < 0; t--) {
            NSString *spoken = self.lastSpokenTail[t];
            if (spoken.length < 16) continue;
            NSString *tailNeedle = [spoken substringFromIndex:(spoken.length > 28 ? spoken.length - 28 : 0)];
            for (NSInteger i = 0; i < searchLimit; i++) {
                if ([self.chunks[i] isEqualToString:spoken] || [self.chunks[i] containsString:tailNeedle]) {
                    matchedEnd = i;
                    break;
                }
            }
        }
        self.lastSpokenTail = nil;
        if (matchedEnd >= 0) {
            if (matchedEnd + 1 >= (NSInteger)self.chunks.count) {
                [self updateMiniPlayerUIWithState:@"Đã đọc hết" dotColor:[UIColor systemGrayColor]];
                return;
            }
            startIdx = matchedEnd + 1;
        }
    }
    self.lastSpokenTail = nil;

    NSError *audioErr = nil;
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback
                                            mode:AVAudioSessionModeSpokenAudio
                                         options:0
                                           error:&audioErr];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
    [self ensureKeepAlivePlayer];

    [self setupRemoteCommandsOnce];
    self.sessionToken++;
    if (!self.listenSessionStart) {
        self.listenSessionStart = [NSDate date];
    }
    self.pagesReadCount++;
    [self startListenUiTimer];
    self.lastPageSignature = [cleaned substringToIndex:MIN((NSUInteger)80, cleaned.length)];
    [self.visitedPageSignatures addObject:self.lastPageSignature];
    UIWindow *curWin = [self appContentWindow];
    UIView *curRoot = curWin ? ([self topViewControllerFrom:curWin.rootViewController].view ?: curWin) : nil;
    UIScrollView *curSV = curRoot ? [self primaryReaderScrollViewInRoot:curRoot] : nil;
    self.hasPageStartScrollOffset = (curSV != nil);
    if (curSV) self.pageStartScrollOffset = curSV.contentOffset;
    self.currentChunk = startIdx;
    self.isPlaying = YES;
    self.isPaused = NO;
    if (self.keepScreenOn) [UIApplication sharedApplication].idleTimerDisabled = YES;
    if (!self.isMinimized) {
        [self showMiniPlayerAnimated];
    }
    [self bringToFrontIfNeeded];
    [self playCurrentChunk];
}

- (void)minimizePlayerTapped {
    self.isMinimized = YES;
    if (self.miniPlayer.hidden) return;
    [UIView animateWithDuration:0.22 animations:^{
        self.miniPlayer.alpha = 0.0;
        self.miniPlayer.transform = CGAffineTransformMakeScale(0.92, 0.92);
    } completion:^(BOOL finished) {
        self.miniPlayer.hidden = YES;
        self.miniPlayer.alpha = 1.0;
        self.miniPlayer.transform = CGAffineTransformIdentity;
    }];
}

- (void)showMiniPlayerAnimated {
    self.isMinimized = NO;
    [self syncBgThemeUI];
    if (!self.miniPlayer.hidden && self.miniPlayer.alpha > 0.9) return;
    self.miniPlayer.hidden = NO;
    self.miniPlayer.alpha = 0.0;
    self.miniPlayer.transform = CGAffineTransformMakeScale(0.94, 0.94);
    [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.80 initialSpringVelocity:0.5 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self.miniPlayer.alpha = 1.0;
        self.miniPlayer.transform = CGAffineTransformIdentity;
    } completion:nil];
}

- (NSString *)shortVoiceDisplayName {
    BOOL isEn = [self.ttsLang isEqualToString:@"en"];
    if ([self.selectedVoiceId isEqualToString:@"google_vi"]) return @"Google";
    if ([self.selectedVoiceId isEqualToString:@"google_slow"]) return isEn ? @"GG Slow" : @"GG Nhẹ";
    if ([self.selectedVoiceId hasPrefix:@"vieneu_"]) {
        NSString *vn = [self.selectedVoiceId substringFromIndex:7];
        return vn.length > 14 ? [[vn substringToIndex:13] stringByAppendingString:@"…"] : vn;
    }
    NSString *title = self.selectedVoiceTitle ?: @"TTS";
    NSRange openParen = [title rangeOfString:@"("];
    NSRange closeParen = [title rangeOfString:@")"];
    if (openParen.location != NSNotFound && closeParen.location > openParen.location + 1) {
        NSString *inner = [[title substringWithRange:NSMakeRange(openParen.location + 1, closeParen.location - openParen.location - 1)] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (inner.length > 0 && inner.length <= 14) return inner;
    }
    return title.length > 14 ? [[title substringToIndex:13] stringByAppendingString:@"…"] : title;
}

- (NSString *)localizedStatusState:(NSString *)stateText {
    if (![self.ttsLang isEqualToString:@"en"]) return stateText;
    static NSDictionary<NSString *, NSString *> *enMap = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        enMap = @{
            @"Đang đọc": @"Reading",
            @"Tạm dừng": @"Paused",
            @"Đang tải": @"Loading",
            @"Đang lật trang": @"Next page",
            @"Hết trang": @"End of page",
            @"Đã đọc xong": @"Finished",
            @"Đã đọc hết": @"Finished",
            @"Mạng lag, thử lại": @"Retrying…"
        };
    });
    return enMap[stateText] ?: stateText;
}

- (NSString *)formattedStatusTextWithState:(NSString *)stateText {
    BOOL isEn = [self.ttsLang isEqualToString:@"en"];
    NSInteger idx = MIN(self.currentChunk + 1, (NSInteger)self.chunks.count);
    NSTimeInterval totalSec = self.listenAccumulatedSec + (self.listenSessionStart ? [[NSDate date] timeIntervalSinceDate:self.listenSessionStart] : 0);
    NSInteger totalInt = MAX(0, (NSInteger)totalSec);
    NSInteger mins = totalInt / 60;
    NSInteger secs = totalInt % 60;
    NSString *vName = [self shortVoiceDisplayName];
    NSString *locState = [self localizedStatusState:stateText];
    NSString *pageUnit = isEn ? @"p" : @"t";
    return [NSString stringWithFormat:@"%@ %ld/%lu · %@ · 🎧%02ld:%02ld · %ld%@",
            locState, (long)idx, (unsigned long)self.chunks.count, vName, (long)mins, (long)secs, (long)MAX(1, self.pagesReadCount), pageUnit];
}

- (void)updateMiniPlayerUIWithState:(NSString *)stateText dotColor:(UIColor *)dotColor {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.statusLabel.text = [self formattedStatusTextWithState:stateText];
        self.statusDot.backgroundColor = dotColor;

        if (!self.isPaused && self.isPlaying && !self.isInBackground) {
            if (![self.statusDot.layer animationForKey:@"pulse"]) {
                CABasicAnimation *pulse = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
                pulse.duration = 0.8;
                pulse.fromValue = @(0.9);
                pulse.toValue = @(1.35);
                pulse.autoreverses = YES;
                pulse.repeatCount = HUGE_VALF;
                [self.statusDot.layer addAnimation:pulse forKey:@"pulse"];
            }
        } else {
            [self.statusDot.layer removeAnimationForKey:@"pulse"];
        }

        if (self.currentChunk >= 0 && self.currentChunk < (NSInteger)self.chunks.count) {
            NSString *nextText = self.chunks[self.currentChunk];
            if (![self.snippetLabel.text isEqualToString:nextText]) {
                [UIView transitionWithView:self.snippetLabel duration:0.20 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
                    self.snippetLabel.text = nextText;
                } completion:nil];
            }
            if (self.isPlaying && !self.isPaused) {
                [self highlightChunkInReader:nextText];
            }
        }
        [self updateNowPlayingInfo];
        [self.playPauseBtn setTitle:(self.isPaused ? @"▶" : @"⏸") forState:UIControlStateNormal];
        [self.speedBtn setTitle:[NSString stringWithFormat:@"%.2gx", self.speedMultiplier] forState:UIControlStateNormal];
        self.autoBtn.backgroundColor = self.autoTurnPage
            ? [[UIColor systemGreenColor] colorWithAlphaComponent:0.35]
            : [UIColor colorWithWhite:1.0 alpha:0.10];
        [self updateSleepButtonTitle];
        [self.voiceBtn setTitle:([self.ttsLang isEqualToString:@"en"] ? @"Voice ▾" : @"Giọng ▾") forState:UIControlStateNormal];
    });
}

- (BOOL)isOnlineVoiceSelected {
    if (self.netMode == 2) return NO; // Offline-only mode
    if (self.netMode == 0 && self.isOnCellular) return NO; // WiFi-only mode: auto fallback to iOS Offline on 4G
    return [self.selectedVoiceId hasPrefix:@"google_"];
}

- (NSString *)urlEncodeQueryValue:(NSString *)str {
    NSMutableCharacterSet *allowed = [[NSCharacterSet URLQueryAllowedCharacterSet] mutableCopy];
    [allowed removeCharactersInString:@"&+=#?/"];
    return [str stringByAddingPercentEncodingWithAllowedCharacters:allowed] ?: @"";
}

- (void)fetchGoogleTTSForIndex:(NSInteger)idx token:(NSUInteger)token attempt:(NSInteger)attempt completion:(void(^)(NSData * _Nullable mp3))completion {
    if (token != self.sessionToken || idx < 0 || idx >= (NSInteger)self.chunks.count) {
        if (completion) completion(nil);
        return;
    }
    NSData *cached = self.audioCache[@(idx)];
    if (cached) {
        if (completion) completion(cached);
        return;
    }
    NSString *text = [[VieNeuEngine shared] normalizeTextIfReady:self.chunks[idx]];
    NSString *encoded = [self urlEncodeQueryValue:text];
    NSString *spdParam = [self.selectedVoiceId isEqualToString:@"google_slow"] ? @"&ttsspeed=0.88" : @"";
    NSString *tl = [self.ttsLang isEqualToString:@"en"] ? @"en" : @"vi";
    NSString *urlStr = (attempt == 0)
        ? [NSString stringWithFormat:@"https://translate.google.com/translate_tts?ie=UTF-8&tl=%@&client=tw-ob%@&q=%@", tl, spdParam, encoded]
        : [NSString stringWithFormat:@"https://translate.googleapis.com/translate_tts?ie=UTF-8&tl=%@&client=gtx%@&q=%@", tl, spdParam, encoded];
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) { if (completion) completion(nil); return; }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.timeoutInterval = 10.0;
    [req setValue:@"Mozilla/5.0 (iPhone; CPU iPhone OS 16_3 like Mac OS X) AppleWebKit/605.1.15" forHTTPHeaderField:@"User-Agent"];
    [req setValue:@"https://translate.google.com/" forHTTPHeaderField:@"Referer"];

    __block NSURLSessionDataTask *task = nil;
    __weak typeof(self) weakSelf = self;
    task = [self.ttsSession dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (task) [weakSelf.activeTasks removeObject:task];
            if (!weakSelf || token != weakSelf.sessionToken) return;
            NSHTTPURLResponse *http = (NSHTTPURLResponse *)resp;
            if (!err && http.statusCode == 200 && data.length > 160) {
                weakSelf.audioCache[@(idx)] = data;
                if (completion) completion(data);
            } else if (attempt < 2) {
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.30 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    [weakSelf fetchGoogleTTSForIndex:idx token:token attempt:(attempt + 1) completion:completion];
                });
            } else {
                if (completion) completion(nil);
            }
        });
    }];
    [self.activeTasks addObject:task];
    [task resume];
}

- (void)fetchGoogleTTSForIndex:(NSInteger)idx token:(NSUInteger)token completion:(void(^)(NSData * _Nullable mp3))completion {
    [self fetchGoogleTTSForIndex:idx token:token attempt:0 completion:completion];
}

- (void)findScrollViewsInView:(UIView *)view out:(NSMutableArray<UIScrollView *> *)out {
    if (view.hidden || view.alpha < 0.01) return;
    if ([view isKindOfClass:[UIScrollView class]]) {
        [out addObject:(UIScrollView *)view];
    }
    for (UIView *sub in view.subviews) {
        [self findScrollViewsInView:sub out:out];
    }
}

- (UIScrollView *)primaryReaderScrollViewInRoot:(UIView *)scanRoot {
    if (!scanRoot) return nil;
    NSMutableArray<UIScrollView *> *scrolls = [NSMutableArray array];
    [self findScrollViewsInView:scanRoot out:scrolls];
    UIScrollView *bestScroll = nil;
    CGFloat bestArea = 0;
    for (UIScrollView *sv in scrolls) {
        CGFloat area = sv.bounds.size.width * sv.bounds.size.height;
        if (area > bestArea && (sv.contentSize.width > sv.bounds.size.width + 20 || sv.contentSize.height > sv.bounds.size.height + 20)) {
            bestArea = area;
            bestScroll = sv;
        }
    }
    return bestScroll;
}

- (void)autoAdvancePageAndContinue {
    if (!self.autoTurnPage || !self.isPlaying || self.isPaused) {
        [self stopInternalOnly];
        [self updateMiniPlayerUIWithState:@"Đã đọc xong" dotColor:[UIColor systemGrayColor]];
        return;
    }

    UIWindow *appWin = [self appContentWindow];
    UIViewController *topVC = [self topViewControllerFrom:appWin.rootViewController];
    while (topVC.presentingViewController &&
           (topVC.modalPresentationStyle == UIModalPresentationPopover ||
            topVC.modalPresentationStyle == UIModalPresentationFormSheet ||
            topVC.modalPresentationStyle == UIModalPresentationPageSheet ||
            [topVC isKindOfClass:[UIAlertController class]])) {
        topVC = topVC.presentingViewController;
    }
    UIView *scanRoot = topVC.view ?: appWin;
    UIScrollView *bestScroll = [self primaryReaderScrollViewInRoot:scanRoot];

    BOOL didScroll = NO;
    BOOL userAlreadyScrolled = NO;
    if (bestScroll) {
        CGPoint off = bestScroll.contentOffset;
        if (self.hasPageStartScrollOffset &&
            (off.y > self.pageStartScrollOffset.y + bestScroll.bounds.size.height * 0.22 ||
             off.x > self.pageStartScrollOffset.x + 30.0)) {
            // User manually scrolled while TTS was finishing the previous screen; read from here instead of double-scrolling
            didScroll = YES;
            userAlreadyScrolled = YES;
        } else if (bestScroll.contentSize.width > bestScroll.bounds.size.width + 20) {
            CGFloat nextX = off.x + bestScroll.bounds.size.width;
            if (nextX < bestScroll.contentSize.width - 10) {
                [bestScroll setContentOffset:CGPointMake(nextX, off.y) animated:YES];
                didScroll = YES;
            }
        } else if (bestScroll.contentSize.height > bestScroll.bounds.size.height + 20) {
            CGFloat maxY = MAX(0, bestScroll.contentSize.height - bestScroll.bounds.size.height);
            CGFloat nextY = MIN(off.y + bestScroll.bounds.size.height * 0.85, maxY);
            if (nextY > off.y + 10) {
                [bestScroll setContentOffset:CGPointMake(off.x, nextY) animated:YES];
                didScroll = YES;
            }
        }
    }

    if (!didScroll) {
        [self stopInternalOnly];
        [self updateMiniPlayerUIWithState:@"Hết trang" dotColor:[UIColor systemGrayColor]];
        return;
    }

    [self updateMiniPlayerUIWithState:@"Đang lật trang" dotColor:[UIColor systemTealColor]];
    NSArray<NSString *> *prevTail = self.lastSpokenTail;
    NSUInteger tok = self.sessionToken;
    double waitSec = userAlreadyScrolled ? 0.08 : 0.75;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(waitSec * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (tok != self.sessionToken || !self.isPlaying || self.isPaused) return;
        [self extractVisibleTextWithCompletion:^(NSString *text, NSString *debugInfo) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (tok != self.sessionToken || !self.isPlaying || self.isPaused) return;
                NSString *cleaned = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (cleaned.length > 60) {
                    NSString *newSig = [cleaned substringToIndex:MIN((NSUInteger)80, cleaned.length)];
                    if (![newSig isEqualToString:self.lastPageSignature] &&
                        ![self.visitedPageSignatures containsObject:newSig]) {
                        self.lastSpokenTail = prevTail;
                        [self startTTSWithText:cleaned jumpToSnippet:nil debugInfo:debugInfo];
                        return;
                    }
                }
                [self stopInternalOnly];
                [self updateMiniPlayerUIWithState:@"Đã đọc hết" dotColor:[UIColor systemGrayColor]];
            });
        }];
    });
}

- (void)fetchVieNeuTTSForIndex:(NSInteger)idx token:(NSUInteger)token completion:(void (^ _Nullable)(NSData * _Nullable wav, NSString * _Nullable errMsg))completion {
    if (token != self.sessionToken || idx < 0 || idx >= (NSInteger)self.chunks.count) {
        if (completion) completion(nil, nil);
        return;
    }
    NSData *cached = self.audioCache[@(idx)];
    if (cached) {
        if (completion) completion(cached, nil);
        return;
    }
    NSString *text = self.chunks[idx];
    NSString *vName = [self.selectedVoiceId hasPrefix:@"vieneu_"] ? [self.selectedVoiceId substringFromIndex:7] : @"Hải Đăng";
    static dispatch_queue_t vnQueue = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        vnQueue = dispatch_queue_create("com.vietsourcetools.vieneu", DISPATCH_QUEUE_SERIAL);
    });
    __weak typeof(self) weakSelf = self;
    dispatch_async(vnQueue, ^{
        if (!weakSelf || token != weakSelf.sessionToken) return;
        NSData *wav = nil;
        NSString *errMsg = nil;
        BOOL ok = [[VieNeuEngine shared] synthesizeText:text voiceId:vName outWavData:&wav error:&errMsg];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!weakSelf || token != weakSelf.sessionToken) return;
            if (ok && wav.length > 44) {
                weakSelf.audioCache[@(idx)] = wav;
                if (completion) completion(wav, nil);
            } else {
                if (completion) completion(nil, errMsg ?: @"VieNeu error");
            }
        });
    });
}

- (void)playCurrentChunk {
    if (self.currentChunk < 0 || self.currentChunk >= (NSInteger)self.chunks.count) {
        if (self.sleepMinutes == -1) {
            [self stopAndHidePlayer];
            return;
        }
        if (self.chunks.count > 0) {
            NSInteger start = MAX(0, (NSInteger)self.chunks.count - 4);
            self.lastSpokenTail = [self.chunks subarrayWithRange:NSMakeRange(start, self.chunks.count - start)];
        }
        [self autoAdvancePageAndContinue];
        return;
    }

    // Evict old cached audio to keep memory minimal
    for (NSNumber *k in [self.audioCache allKeys]) {
        if (k.integerValue < self.currentChunk - 1 || k.integerValue > self.currentChunk + 3) {
            [self.audioCache removeObjectForKey:k];
        }
    }

    NSUInteger tok = self.sessionToken;
    self.isPaused = NO;

    if ([self.selectedVoiceId hasPrefix:@"vieneu_"]) {
        if (![[VieNeuEngine shared] isModelReady]) {
            [self speakChunkOffline:self.currentChunk];
            return;
        }
        [self updateMiniPlayerUIWithState:@"Đang tải" dotColor:[UIColor systemYellowColor]];
        [self fetchVieNeuTTSForIndex:self.currentChunk token:tok completion:^(NSData *wav, NSString *errMsg) {
            if (tok != self.sessionToken || self.isPaused) return;
            if (wav && [self playAudioData:wav ext:@"wav" token:tok]) {
                [self updateMiniPlayerUIWithState:@"Đang đọc" dotColor:[UIColor systemGreenColor]];
                [self fetchVieNeuTTSForIndex:(self.currentChunk + 1) token:tok completion:nil];
                [self fetchVieNeuTTSForIndex:(self.currentChunk + 2) token:tok completion:nil];
                return;
            }
            if (self.fallbackToOfflineEnabled) {
                [self speakChunkOffline:self.currentChunk];
            } else {
                [self updateMiniPlayerUIWithState:(errMsg ?: @"VieNeu lỗi") dotColor:[UIColor systemRedColor]];
            }
        }];
    } else if ([self isOnlineVoiceSelected]) {
        [self updateMiniPlayerUIWithState:@"Đang tải" dotColor:[UIColor systemYellowColor]];
        [self fetchGoogleTTSForIndex:self.currentChunk token:tok completion:^(NSData *mp3) {
            if (tok != self.sessionToken || self.isPaused) return;
            if (mp3 && [self playAudioData:mp3 ext:@"mp3" token:tok]) {
                [self updateMiniPlayerUIWithState:@"Đang đọc" dotColor:[UIColor systemGreenColor]];
                [self fetchGoogleTTSForIndex:(self.currentChunk + 1) token:tok completion:nil];
                [self fetchGoogleTTSForIndex:(self.currentChunk + 2) token:tok completion:nil];
                return;
            }
            if (self.fallbackToOfflineEnabled) {
                [self speakChunkOffline:self.currentChunk];
            } else {
                [self updateMiniPlayerUIWithState:@"Mạng lag, thử lại" dotColor:[UIColor systemOrangeColor]];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (tok != self.sessionToken || !self.isPlaying || self.isPaused) return;
                    [self playCurrentChunk];
                });
            }
        }];
    } else {
        [self speakChunkOffline:self.currentChunk];
    }
}

- (AVSpeechSynthesisVoice *)bestVietnameseVoice {
    NSArray<AVSpeechSynthesisVoice *> *voices = [AVSpeechSynthesisVoice speechVoices];
    NSString *pref = [self.ttsLang isEqualToString:@"en"] ? @"en" : @"vi";
    AVSpeechSynthesisVoice *fallback = [AVSpeechSynthesisVoice voiceWithLanguage:([pref isEqualToString:@"en"] ? @"en-US" : @"vi-VN")];
    for (AVSpeechSynthesisVoice *v in voices) {
        if ([v.identifier isEqualToString:self.selectedVoiceId]) return v;
    }
    for (AVSpeechSynthesisVoice *v in voices) {
        if ([v.language hasPrefix:pref]) {
            if (v.quality == AVSpeechSynthesisVoiceQualityEnhanced) return v;
            if (!fallback) fallback = v;
        }
    }
    return fallback;
}

- (void)speakChunkOffline:(NSInteger)idx {
    if (!self.synthesizer) {
        self.synthesizer = [[AVSpeechSynthesizer alloc] init];
        self.synthesizer.delegate = self;
    }
    [self.synthesizer stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];

    NSString *spokenText = [[VieNeuEngine shared] normalizeTextIfReady:self.chunks[idx]];
    AVSpeechUtterance *utt = [AVSpeechUtterance speechUtteranceWithString:spokenText];
    AVSpeechSynthesisVoice *voice = [self bestVietnameseVoice];
    if (voice) utt.voice = voice;
    utt.volume = self.ttsVolume;
    if ([self.selectedVoiceId isEqualToString:@"ios_male"]) utt.pitchMultiplier = MIN(2.0f, MAX(0.5f, 0.85f * self.pitchMultiplier));
    else if ([self.selectedVoiceId isEqualToString:@"ios_female"]) utt.pitchMultiplier = MIN(2.0f, MAX(0.5f, 1.15f * self.pitchMultiplier));
    else utt.pitchMultiplier = MIN(2.0f, MAX(0.5f, self.pitchMultiplier));

    utt.rate = MIN(MAX(AVSpeechUtteranceDefaultSpeechRate * self.speedMultiplier, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate);
    [self.synthesizer speakUtterance:utt];
    NSString *st = (self.netMode == 0 && self.isOnCellular && ([self.selectedVoiceId hasPrefix:@"edge_"] || [self.selectedVoiceId hasPrefix:@"google_"]))
        ? @"Offline (4G)"
        : @"Đang đọc";
    [self updateMiniPlayerUIWithState:st dotColor:[UIColor systemGreenColor]];
}

#pragma mark - Delegates

- (BOOL)playAudioData:(NSData *)data ext:(NSString *)ext token:(NSUInteger)tok {
    if (data.length < 44) return NO;
    NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"vstts_cur.%@", ext ?: @"mp3"]];
    if (![data writeToFile:tmpPath atomically:YES]) return NO;

    NSError *err = nil;
    AVAudioFile *file = [[AVAudioFile alloc] initForReading:[NSURL fileURLWithPath:tmpPath] error:&err];
    if (file && !err && file.length > 0) {
        if (!self.ttsEngine) {
            self.ttsEngine = [[AVAudioEngine alloc] init];
            self.ttsPlayerNode = [[AVAudioPlayerNode alloc] init];
            self.ttsPitchNode = [[AVAudioUnitTimePitch alloc] init];
            [self.ttsEngine attachNode:self.ttsPlayerNode];
            [self.ttsEngine attachNode:self.ttsPitchNode];
            [self.ttsEngine connect:self.ttsPlayerNode to:self.ttsPitchNode format:nil];
            [self.ttsEngine connect:self.ttsPitchNode to:self.ttsEngine.mainMixerNode format:nil];
        }
        [self.ttsPlayerNode stop];
        self.ttsPitchNode.rate = self.speedMultiplier;
        self.ttsPitchNode.pitch = 1200.0f * log2f(MAX(0.5f, self.pitchMultiplier));
        self.ttsEngine.mainMixerNode.outputVolume = self.ttsVolume;

        if (!self.ttsEngine.isRunning) {
            NSError *startErr = nil;
            [self.ttsEngine startAndReturnError:&startErr];
            if (startErr) goto fallback_player;
        }

        self.curAudioFile = file;
        self.curAudioDuration = (double)file.length / MAX(1.0, file.processingFormat.sampleRate);
        self.curAudioStartDate = [NSDate date];
        self.curAudioPausedOffset = 0.0;
        NSUInteger playId = ++self.enginePlaySerial;
        __weak typeof(self) weakSelf = self;
        [self.ttsPlayerNode scheduleFile:file
                                  atTime:nil
                  completionCallbackType:AVAudioPlayerNodeCompletionDataPlayedBack
                       completionHandler:^(AVAudioPlayerNodeCompletionCallbackType callbackType) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!weakSelf || playId != weakSelf.enginePlaySerial || tok != weakSelf.sessionToken) return;
                if (!weakSelf.isPlaying || weakSelf.isPaused) return;
                weakSelf.currentChunk++;
                [weakSelf playCurrentChunk];
            });
        }];
        [self.ttsPlayerNode play];
        return YES;
    }

fallback_player:
    self.audioPlayer = [[AVAudioPlayer alloc] initWithData:data error:&err];
    if (self.audioPlayer && !err) {
        self.audioPlayer.delegate = self;
        self.audioPlayer.enableRate = YES;
        self.audioPlayer.rate = self.speedMultiplier;
        self.audioPlayer.volume = self.ttsVolume;
        [self.audioPlayer prepareToPlay];
        [self.audioPlayer play];
        return YES;
    }
    return NO;
}

- (NSTimeInterval)currentPlaybackElapsed {
    if (self.audioPlayer) return self.audioPlayer.currentTime;
    if (self.ttsPlayerNode && self.curAudioStartDate) {
        if (self.isPaused) return self.curAudioPausedOffset;
        return (self.curAudioPausedOffset + [[NSDate date] timeIntervalSinceDate:self.curAudioStartDate]) * self.speedMultiplier;
    }
    return 0.0;
}

- (NSTimeInterval)currentPlaybackDuration {
    if (self.audioPlayer) return self.audioPlayer.duration;
    return self.curAudioDuration;
}

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    if (!self.isPlaying || self.isPaused) return;
    self.currentChunk++;
    [self playCurrentChunk];
}

- (void)speechSynthesizer:(AVSpeechSynthesizer *)synthesizer didFinishSpeechUtterance:(AVSpeechUtterance *)utterance {
    if (!self.isPlaying || self.isPaused) return;
    self.currentChunk++;
    [self playCurrentChunk];
}

#pragma mark - Mini Player Actions

- (void)togglePlayPauseTapped {
    if (!self.isPlaying) {
        [self playCurrentChunk];
        return;
    }
    if (self.isPaused) {
        self.isPaused = NO;
        if (!self.listenSessionStart) self.listenSessionStart = [NSDate date];
        [self startListenUiTimer];
        if (self.keepScreenOn) [UIApplication sharedApplication].idleTimerDisabled = YES;
        if (self.ttsPlayerNode && self.curAudioFile) {
            if (!self.ttsEngine.isRunning) [self.ttsEngine startAndReturnError:nil];
            self.curAudioStartDate = [NSDate date];
            [self.ttsPlayerNode play];
            [self updateMiniPlayerUIWithState:@"Đang đọc" dotColor:[UIColor systemGreenColor]];
        } else if (self.audioPlayer) {
            [self.audioPlayer play];
            [self updateMiniPlayerUIWithState:@"Đang đọc" dotColor:[UIColor systemGreenColor]];
        } else if (self.synthesizer.isPaused) {
            [self.synthesizer continueSpeaking];
            [self updateMiniPlayerUIWithState:@"Đang đọc" dotColor:[UIColor systemGreenColor]];
        } else {
            [self playCurrentChunk];
        }
    } else {
        self.isPaused = YES;
        [self.listenUiTimer invalidate];
        self.listenUiTimer = nil;
        if (self.listenSessionStart) {
            self.listenAccumulatedSec += [[NSDate date] timeIntervalSinceDate:self.listenSessionStart];
            self.listenSessionStart = nil;
        }
        [UIApplication sharedApplication].idleTimerDisabled = NO;
        if (self.ttsPlayerNode && self.ttsPlayerNode.isPlaying) {
            if (self.curAudioStartDate) {
                self.curAudioPausedOffset += [[NSDate date] timeIntervalSinceDate:self.curAudioStartDate];
                self.curAudioStartDate = nil;
            }
            [self.ttsPlayerNode pause];
        }
        if (self.audioPlayer.isPlaying) [self.audioPlayer pause];
        if (self.synthesizer.isSpeaking) [self.synthesizer pauseSpeakingAtBoundary:AVSpeechBoundaryWord];
        [self updateMiniPlayerUIWithState:@"Tạm dừng" dotColor:[UIColor systemOrangeColor]];
    }
}

- (void)prevChunkTapped {
    if (self.chunks.count == 0) return;
    [self stopAudioOnly];
    self.isPlaying = YES;
    self.currentChunk = MAX(0, self.currentChunk - 1);
    [self playCurrentChunk];
}

- (void)nextChunkTapped {
    if (self.chunks.count == 0) return;
    [self stopAudioOnly];
    self.isPlaying = YES;
    self.currentChunk = MIN((NSInteger)self.chunks.count - 1, self.currentChunk + 1);
    [self playCurrentChunk];
}

- (void)cycleSpeedTapped {
    if (self.speedMultiplier < 1.1f) self.speedMultiplier = 1.25f;
    else if (self.speedMultiplier < 1.4f) self.speedMultiplier = 1.5f;
    else if (self.speedMultiplier < 1.8f) self.speedMultiplier = 2.0f;
    else if (self.speedMultiplier < 2.3f) self.speedMultiplier = 2.5f;
    else if (self.speedMultiplier < 2.8f) self.speedMultiplier = 3.0f;
    else self.speedMultiplier = 1.0f;

    [[NSUserDefaults standardUserDefaults] setFloat:self.speedMultiplier forKey:@"VSToolsSpeed"];
    if (self.ttsPitchNode) self.ttsPitchNode.rate = self.speedMultiplier;
    if (self.audioPlayer) self.audioPlayer.rate = self.speedMultiplier;
    [self updateMiniPlayerUIWithState:(self.isPaused ? @"Tạm dừng" : @"Đang đọc")
                             dotColor:(self.isPaused ? [UIColor systemOrangeColor] : [UIColor systemGreenColor])];
}

- (void)toggleAutoNextTapped {
    self.autoTurnPage = !self.autoTurnPage;
    [self updateMiniPlayerUIWithState:(self.isPaused ? @"Tạm dừng" : @"Đang đọc")
                             dotColor:(self.isPaused ? [UIColor systemOrangeColor] : [UIColor systemGreenColor])];
}

- (void)selectVoiceId:(NSString *)vid title:(NSString *)title {
    self.selectedVoiceId = vid;
    self.selectedVoiceTitle = title;
    [[NSUserDefaults standardUserDefaults] setObject:vid forKey:@"VSToolsVoiceId"];
    [[NSUserDefaults standardUserDefaults] setObject:title forKey:@"VSToolsVoiceTitle"];
    [self.audioCache removeAllObjects];
    [self stopAudioOnly];
    if (self.chunks.count > 0) {
        NSString *curText = (self.currentChunk >= 0 && self.currentChunk < (NSInteger)self.chunks.count)
            ? self.chunks[self.currentChunk]
            : nil;
        NSUInteger maxLen = [vid hasPrefix:@"google_"] ? 155 : 220;
        BOOL needsRebuild = NO;
        for (NSString *c in self.chunks) {
            if (c.length > maxLen) { needsRebuild = YES; break; }
        }
        if (needsRebuild) {
            NSString *joined = [self.chunks componentsJoinedByString:@"\n"];
            [self buildChunksFromText:joined];
            if (curText.length >= 4) {
                NSString *anchor = [curText substringToIndex:MIN((NSUInteger)24, curText.length)];
                for (NSInteger i = 0; i < (NSInteger)self.chunks.count; i++) {
                    if ([self.chunks[i] rangeOfString:anchor options:NSCaseInsensitiveSearch].location != NSNotFound ||
                        [curText rangeOfString:self.chunks[i] options:NSCaseInsensitiveSearch].location != NSNotFound) {
                        self.currentChunk = i;
                        break;
                    }
                }
            }
            self.currentChunk = MIN(self.currentChunk, MAX(0, (NSInteger)self.chunks.count - 1));
        }
        self.isPlaying = YES;
        [self playCurrentChunk];
    }
}

- (void)updateSleepButtonTitle {
    if (!self.sleepBtn) return;
    if (self.sleepMinutes == -1) {
        [self.sleepBtn setTitle:@"Hết" forState:UIControlStateNormal];
        self.sleepBtn.backgroundColor = [[UIColor systemPurpleColor] colorWithAlphaComponent:0.45];
    } else if (self.sleepMinutes > 0 && self.sleepEndDate) {
        NSTimeInterval rem = [self.sleepEndDate timeIntervalSinceNow];
        NSInteger mins = MAX(1, (NSInteger)ceil(rem / 60.0));
        [self.sleepBtn setTitle:[NSString stringWithFormat:@"%ldm", (long)mins] forState:UIControlStateNormal];
        self.sleepBtn.backgroundColor = [[UIColor systemPurpleColor] colorWithAlphaComponent:0.45];
    } else {
        [self.sleepBtn setTitle:@"⏱" forState:UIControlStateNormal];
        self.sleepBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.10];
    }
}

- (BOOL)isEnglishUI {
    return [self.uiLang isEqualToString:@"en"];
}

- (void)refreshUILanguageLabels {
    BOOL en = [self isEnglishUI];
    [self.voiceBtn setTitle:(en ? @"Voice ▾" : @"Giọng ▾") forState:UIControlStateNormal];
    [self.scrollBtn setTitle:(en ? @"📜 Scroll" : @"📜 Cuộn") forState:UIControlStateNormal];
    [self.langBtn setTitle:(en ? @"🌐 EN" : @"🌐 VI") forState:UIControlStateNormal];
    self.pitchLabel.text = [NSString stringWithFormat:(en ? @"🎵 Pitch: %.2fx" : @"🎵 Cao độ: %.2fx"), self.pitchMultiplier];
    [self syncBgThemeUI];
    [self updateSleepButtonTitle];
}

- (void)applySleepMinutes:(NSInteger)mins {
    self.sleepMinutes = mins;
    [self.sleepCheckTimer invalidate];
    self.sleepCheckTimer = nil;

    if (self.sleepMinutes > 0) {
        self.sleepEndDate = [NSDate dateWithTimeIntervalSinceNow:(self.sleepMinutes * 60.0)];
        __weak typeof(self) weakSelf = self;
        self.sleepCheckTimer = [NSTimer scheduledTimerWithTimeInterval:5.0 repeats:YES block:^(NSTimer *t) {
            if (!weakSelf || !weakSelf.isPlaying || !weakSelf.sleepEndDate) {
                [t invalidate];
                return;
            }
            if ([weakSelf.sleepEndDate timeIntervalSinceNow] <= 0) {
                [t invalidate];
                weakSelf.sleepCheckTimer = nil;
                weakSelf.sleepMinutes = 0;
                weakSelf.sleepEndDate = nil;
                [weakSelf stopAndHidePlayer];
            } else {
                [weakSelf updateSleepButtonTitle];
            }
        }];
    } else {
        self.sleepEndDate = nil;
    }
    [self updateSleepButtonTitle];
}

- (void)promptCustomSleepMinutes {
    UIViewController *presenter = self.overlayWindow.rootViewController;
    if (!presenter) return;
    BOOL en = [self isEnglishUI];
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:(en ? @"Custom Sleep Timer" : @"Hẹn Giờ Ngủ Tùy Chỉnh")
                                                                   message:(en ? @"Enter minutes (1 - 360):" : @"Nhập số phút muốn hẹn tắt (1 - 360):")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.keyboardType = UIKeyboardTypeNumberPad;
        tf.placeholder = @"e.g. 25";
    }];
    [ac addAction:[UIAlertAction actionWithTitle:(en ? @"Set" : @"Đặt") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSInteger mins = [ac.textFields.firstObject.text integerValue];
        if (mins > 0 && mins <= 360) {
            [self applySleepMinutes:mins];
        }
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:(en ? @"Cancel" : @"Hủy") style:UIAlertActionStyleCancel handler:nil]];
    [presenter presentViewController:ac animated:YES completion:nil];
}

- (void)cycleSleepTimerTapped {
    UIViewController *presenter = self.overlayWindow.rootViewController;
    if (!presenter) return;
    BOOL en = [self isEnglishUI];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:(en ? @"Sleep Timer" : @"Hẹn Giờ Ngủ")
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"Off" : @"Tắt hẹn giờ") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self applySleepMinutes:0];
    }]];
    for (NSNumber *m in @[@10, @15, @30, @45, @60, @90]) {
        NSString *t = [NSString stringWithFormat:(en ? @"%ld minutes" : @"%ld phút"), (long)m.integerValue];
        [sheet addAction:[UIAlertAction actionWithTitle:t style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self applySleepMinutes:m.integerValue];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"Stop at end of page" : @"Hết trang hiện tại") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self applySleepMinutes:-1];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"⏱ Custom minutes..." : @"⏱ Nhập số phút tùy chỉnh...") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self promptCustomSleepMinutes];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"Cancel" : @"Đóng") style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController && self.sleepBtn) {
        sheet.popoverPresentationController.sourceView = self.sleepBtn;
        sheet.popoverPresentationController.sourceRect = self.sleepBtn.bounds;
    }
    [presenter presentViewController:sheet animated:YES completion:nil];
}

- (void)showVoiceDropdownTapped {
    UIViewController *presenter = self.overlayWindow.rootViewController;
    if (!presenter) return;
    BOOL en = [self.ttsLang isEqualToString:@"en"];

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:(en ? @"Select TTS Voice" : @"Chọn Giọng Đọc (TTS)")
                                                                   message:(en ? @"Tip: iPhone Settings → Accessibility → Spoken Content → Voices to download Enhanced voices"
                                                                               : @"Mẹo: Vào Cài đặt iPhone → Trợ năng → Nội dung được đọc → Tiếng Việt để tải giọng Linh (Enhanced)")
                                                            preferredStyle:UIAlertControllerStyleActionSheet];

    if ([[VieNeuEngine shared] isModelReady]) {
        NSArray<NSDictionary<NSString *, NSString *> *> *vnVoices = [[VieNeuEngine shared] availableVoices];
        NSUInteger limit = MIN((NSUInteger)8, vnVoices.count);
        for (NSUInteger i = 0; i < limit; i++) {
            NSString *vid = [@"vieneu_" stringByAppendingString:vnVoices[i][@"id"]];
            NSString *lbl = [NSString stringWithFormat:@"🧠 VieNeu · %@", vnVoices[i][@"label"]];
            NSString *mark = [self.selectedVoiceId isEqualToString:vid] ? @"✓ " : @"";
            [sheet addAction:[UIAlertAction actionWithTitle:[mark stringByAppendingString:lbl] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [self selectVoiceId:vid title:vnVoices[i][@"id"]];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"🗑 Delete VieNeu Offline Pack (~260 MB)" : @"🗑 Xóa gói VieNeu Offline (~260 MB)") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
            if ([self.selectedVoiceId hasPrefix:@"vieneu_"]) {
                [self selectVoiceId:@"google_vi" title:@"Chị Google (Chuẩn)"];
            }
            [[VieNeuEngine shared] deleteModels];
            [self showToast:(en ? @"Deleted VieNeu-TTS offline pack." : @"Đã xóa gói giọng VieNeu-TTS offline.")];
        }]];
    } else {
        [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"⬇️ Download VieNeu-TTS v3 Offline (~260 MB)" : @"⬇️ Tải gói VieNeu-TTS v3 Offline (~260 MB)") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self startVieNeuDownloadFlow];
        }]];
    }

    NSArray<NSArray<NSString *> *> *presets = en ? @[
        @[@"google_vi", @"Google Voice (Standard)"],
        @[@"google_slow", @"Google Voice (Storytelling - Slow)"],
        @[@"ios_male", @"iOS Deep Male (Offline - Pitch 0.85)"],
        @[@"ios_female", @"iOS Clear Female (Offline - Pitch 1.15)"],
    ] : @[
        @[@"google_vi", @"Chị Google (TikTok/CapCut - Chuẩn)"],
        @[@"google_slow", @"Chị Google (Kể Chuyện - Nhẹ)"],
        @[@"ios_male", @"iOS Nam Trầm (Offline - Pitch 0.85)"],
        @[@"ios_female", @"iOS Nữ Thanh (Offline - Pitch 1.15)"],
    ];
    for (NSArray<NSString *> *p in presets) {
        NSString *mark = [self.selectedVoiceId isEqualToString:p[0]] ? @"✓ " : @"";
        [sheet addAction:[UIAlertAction actionWithTitle:[mark stringByAppendingString:p[1]] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self selectVoiceId:p[0] title:p[1]];
        }]];
    }

    NSString *langPrefix = en ? @"en" : @"vi";
    for (AVSpeechSynthesisVoice *v in [AVSpeechSynthesisVoice speechVoices]) {
        if ([v.language hasPrefix:langPrefix]) {
            NSString *q = (v.quality == AVSpeechSynthesisVoiceQualityEnhanced) ? @" (Enhanced)" : @"";
            NSString *title = [NSString stringWithFormat:@"iOS %@%@ [%@]", v.name, q, v.language];
            NSString *mark = [self.selectedVoiceId isEqualToString:v.identifier] ? @"✓ " : @"";
            [sheet addAction:[UIAlertAction actionWithTitle:[mark stringByAppendingString:title] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [self selectVoiceId:v.identifier title:[NSString stringWithFormat:@"iOS %@", v.name]];
            }]];
        }
    }

    [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"Close" : @"Đóng") style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController && self.voiceBtn) {
        sheet.popoverPresentationController.sourceView = self.voiceBtn;
        sheet.popoverPresentationController.sourceRect = self.voiceBtn.bounds;
    }
    [presenter presentViewController:sheet animated:YES completion:nil];
}

- (void)startVieNeuDownloadFlow {
    UIViewController *presenter = self.overlayWindow.rootViewController;
    if (!presenter) return;
    BOOL en = [self isEnglishUI];
    UIAlertController *progAlert = [UIAlertController alertControllerWithTitle:(en ? @"Downloading VieNeu-TTS v3" : @"Đang tải VieNeu-TTS v3")
                                                                       message:(en ? @"Preparing (~260 MB)..." : @"Đang chuẩn bị (~260 MB)...")
                                                                preferredStyle:UIAlertControllerStyleAlert];
    [presenter presentViewController:progAlert animated:YES completion:nil];

    [[VieNeuEngine shared] downloadModelsWithProgress:^(float progress, NSString *statusText) {
        progAlert.message = [NSString stringWithFormat:@"%.0f%% · %@", progress * 100.0f, statusText];
    } completion:^(BOOL success, NSString * _Nullable errorMsg) {
        [progAlert dismissViewControllerAnimated:YES completion:^{
            if (success) {
                [self selectVoiceId:@"vieneu_Hải Đăng" title:@"Hải Đăng"];
                [self showToast:(en ? @"VieNeu-TTS v3 ready! Selected voice: Hải Đăng." : @"Đã tải xong VieNeu-TTS v3! Đang chọn giọng: Hải Đăng.")];
            } else {
                [self showToast:[NSString stringWithFormat:(en ? @"Download failed: %@" : @"Tải thất bại: %@"), errorMsg ?: @"Unknown"]];
            }
        }];
    }];
}

- (void)volumeChanged:(UISlider *)sender {
    self.ttsVolume = sender.value;
    if (self.ttsEngine) {
        self.ttsEngine.mainMixerNode.outputVolume = self.ttsVolume;
    }
    if (self.audioPlayer) {
        self.audioPlayer.volume = self.ttsVolume;
    }
}

- (void)startListenUiTimer {
    [self.listenUiTimer invalidate];
    __weak typeof(self) weakSelf = self;
    self.listenUiTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *t) {
        if (!weakSelf || !weakSelf.isPlaying || weakSelf.isPaused) {
            [t invalidate];
            weakSelf.listenUiTimer = nil;
            return;
        }
        if (weakSelf.isInBackground) return;
        NSString *state = [weakSelf.ttsLang isEqualToString:@"en"] ? @"Reading" : @"Đang đọc";
        weakSelf.statusLabel.text = [weakSelf formattedStatusTextWithState:state];
    }];
    [[NSRunLoop mainRunLoop] addTimer:self.listenUiTimer forMode:NSRunLoopCommonModes];
}

- (void)stopAudioOnly {
    self.sessionToken++;
    self.enginePlaySerial++;
    for (NSURLSessionTask *t in [self.activeTasks allObjects]) {
        [t cancel];
    }
    [self.activeTasks removeAllObjects];
    if (self.ttsPlayerNode) {
        [self.ttsPlayerNode stop];
    }
    self.curAudioFile = nil;
    self.curAudioDuration = 0.0;
    self.curAudioStartDate = nil;
    if (self.audioPlayer) {
        self.audioPlayer.delegate = nil;
        [self.audioPlayer stop];
        self.audioPlayer = nil;
    }
    if (self.synthesizer) {
        [self.synthesizer stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    }
}

- (void)stopInternalOnly {
    self.isPlaying = NO;
    self.isPaused = NO;
    [UIApplication sharedApplication].idleTimerDisabled = NO;
    [self stopAudioOnly];
}

- (void)stopAndHidePlayer {
    self.isMinimized = NO;
    [self stopInternalOnly];
    [[VieNeuEngine shared] unloadSessions];
    [self.sleepCheckTimer invalidate];
    self.sleepCheckTimer = nil;
    self.sleepEndDate = nil;
    self.sleepMinutes = 0;
    [self stopAutoScroll];
    [self stopKeepAlivePlayer];
    [self clearHighlightInReader];
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
    [MPNowPlayingInfoCenter defaultCenter].playbackState = MPNowPlayingPlaybackStateStopped;
    [[UIApplication sharedApplication] endReceivingRemoteControlEvents];
    [self.statusDot.layer removeAnimationForKey:@"pulse"];
    [self.chunks removeAllObjects];
    [self.audioCache removeAllObjects];
    [self.visitedPageSignatures removeAllObjects];
    [self.listenUiTimer invalidate];
    self.listenUiTimer = nil;
    self.listenSessionStart = nil;
    self.listenAccumulatedSec = 0;
    self.pagesReadCount = 0;
    [[AVAudioSession sharedInstance] setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:nil];
    [UIView animateWithDuration:0.22 animations:^{
        self.miniPlayer.alpha = 0.0;
        self.miniPlayer.transform = CGAffineTransformMakeScale(0.94, 0.94);
    } completion:^(BOOL finished) {
        self.miniPlayer.hidden = YES;
        self.miniPlayer.alpha = 1.0;
        self.miniPlayer.transform = CGAffineTransformIdentity;
    }];
}

#pragma mark - Lock Screen, Highlight, Expand UI, Rain, AutoScroll, Translate, Export

- (void)setupRemoteCommandsOnce {
    if (self.remoteConfigured) return;
    self.remoteConfigured = YES;
    [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
    MPRemoteCommandCenter *cc = [MPRemoteCommandCenter sharedCommandCenter];
    [cc.playCommand removeTarget:nil];
    [cc.pauseCommand removeTarget:nil];
    [cc.togglePlayPauseCommand removeTarget:nil];
    [cc.nextTrackCommand removeTarget:nil];
    [cc.previousTrackCommand removeTarget:nil];

    cc.playCommand.enabled = YES;
    cc.pauseCommand.enabled = YES;
    cc.togglePlayPauseCommand.enabled = YES;
    cc.nextTrackCommand.enabled = YES;
    cc.previousTrackCommand.enabled = YES;
    __weak typeof(self) weakSelf = self;
    [cc.playCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (weakSelf.isPaused) [weakSelf togglePlayPauseTapped];
        });
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [cc.pauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!weakSelf.isPaused && weakSelf.isPlaying) [weakSelf togglePlayPauseTapped];
        });
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [cc.togglePlayPauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf togglePlayPauseTapped];
        });
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [cc.nextTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf nextChunkTapped];
        });
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [cc.previousTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf prevChunkTapped];
        });
        return MPRemoteCommandHandlerStatusSuccess;
    }];
}

- (void)updateNowPlayingInfo {
    if (!self.isPlaying) return;
    NSString *snip = (self.currentChunk >= 0 && self.currentChunk < (NSInteger)self.chunks.count)
        ? self.chunks[self.currentChunk]
        : @"VietSource TTS";
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    info[MPMediaItemPropertyTitle] = [snip substringToIndex:MIN((NSUInteger)60, snip.length)];
    info[MPMediaItemPropertyArtist] = [NSString stringWithFormat:@"VietSource · %@ (%ld/%lu)",
                                       self.selectedVoiceTitle ?: @"TTS", (long)(self.currentChunk + 1), (unsigned long)self.chunks.count];
    NSTimeInterval dur = [self currentPlaybackDuration] > 0.1 ? [self currentPlaybackDuration] : 10.0;
    NSTimeInterval cur = [self currentPlaybackElapsed];
    info[MPMediaItemPropertyPlaybackDuration] = @(MAX(1.0, dur));
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(cur);
    info[MPNowPlayingInfoPropertyPlaybackRate] = self.isPaused ? @0.0 : @(self.speedMultiplier);
    [MPNowPlayingInfoCenter defaultCenter].playbackState = self.isPaused ? MPNowPlayingPlaybackStatePaused : MPNowPlayingPlaybackStatePlaying;
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
}

- (void)findWebViewsInView:(UIView *)view out:(NSMutableArray<WKWebView *> *)out {
    if (view.hidden || view.alpha < 0.01) return;
    if ([view isKindOfClass:[WKWebView class]]) [out addObject:(WKWebView *)view];
    for (UIView *sub in view.subviews) [self findWebViewsInView:sub out:out];
}

- (UIScrollView *)enclosingScrollViewForView:(UIView *)v {
    for (UIView *cur = v; cur; cur = cur.superview) {
        if ([cur isKindOfClass:[UIScrollView class]]) {
            UIScrollView *sv = (UIScrollView *)cur;
            if (sv.contentSize.height > sv.bounds.size.height + 10 || sv.contentSize.width > sv.bounds.size.width + 10) {
                return sv;
            }
        }
    }
    return nil;
}

- (NSArray<NSValue *> *)exactLineRectsForLabel:(UILabel *)label matchRange:(NSRange)hit chunkLength:(NSUInteger)chunkLen {
    NSAttributedString *attr = label.attributedText;
    if (attr.length == 0) {
        NSString *txt = label.text ?: @"";
        if (txt.length == 0) return @[];
        UIFont *f = label.font ?: [UIFont systemFontOfSize:17.0];
        attr = [[NSAttributedString alloc] initWithString:txt attributes:@{NSFontAttributeName: f}];
    }
    NSUInteger effLen = MIN(MAX(chunkLen, hit.length), attr.length - hit.location);
    if (effLen == 0) return @[];

    NSTextStorage *ts = [[NSTextStorage alloc] initWithAttributedString:attr];
    NSLayoutManager *lm = [[NSLayoutManager alloc] init];
    NSTextContainer *tc = [[NSTextContainer alloc] initWithSize:CGSizeMake(label.bounds.size.width, CGFLOAT_MAX)];
    tc.lineFragmentPadding = 0.0;
    tc.maximumNumberOfLines = (NSUInteger)label.numberOfLines;
    tc.lineBreakMode = label.lineBreakMode;
    [lm addTextContainer:tc];
    [ts addLayoutManager:lm];

    NSRange glyphRange = [lm glyphRangeForCharacterRange:NSMakeRange(hit.location, effLen) actualCharacterRange:NULL];
    NSMutableArray<NSValue *> *out = [NSMutableArray array];
    [lm enumerateEnclosingRectsForGlyphRange:glyphRange withinSelectedGlyphRange:NSMakeRange(NSNotFound, 0) inTextContainer:tc usingBlock:^(CGRect rect, BOOL *stop) {
        if (!CGRectIsEmpty(rect) && rect.size.width > 2 && rect.size.height > 2) {
            CGRect conv = [label convertRect:rect toView:self.overlayWindow];
            [out addObject:[NSValue valueWithCGRect:conv]];
        }
    }];
    return out;
}

- (UIFont *)detectedReaderFontFromView:(UIView *)view {
    if ([view respondsToSelector:@selector(font)]) {
        id f = ((id (*)(id, SEL))objc_msgSend)(view, @selector(font));
        if ([f isKindOfClass:[UIFont class]]) return (UIFont *)f;
    }
    if ([view respondsToSelector:@selector(attributedText)]) {
        id attr = ((id (*)(id, SEL))objc_msgSend)(view, @selector(attributedText));
        if ([attr isKindOfClass:[NSAttributedString class]] && ((NSAttributedString *)attr).length > 0) {
            UIFont *f = [((NSAttributedString *)attr) attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL];
            if ([f isKindOfClass:[UIFont class]]) return f;
        }
    }
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    for (NSString *k in @[@"readerFontSize", @"novelFontSize", @"fontSize", @"textSize"]) {
        double sz = [ud doubleForKey:k];
        if (sz >= 11.0 && sz <= 40.0) return [UIFont systemFontOfSize:(CGFloat)sz];
    }
    return [UIFont systemFontOfSize:18.0];
}

- (NSArray<NSValue *> *)cleanBandRectForRect:(CGRect)rect matchRange:(NSRange)hit inText:(NSString *)fullText chunkLength:(NSUInteger)chunkLen font:(UIFont *)font {
    if (CGRectIsEmpty(rect) || fullText.length == 0) return @[];
    NSUInteger effLen = MIN(MAX(chunkLen, hit.length), fullText.length - hit.location);
    if (effLen == 0) return @[];

    if (fullText.length > effLen + 8 && rect.size.height > 28.0 && rect.size.width > 40.0) {
        UIFont *useFont = font ?: [UIFont systemFontOfSize:18.0];
        NSAttributedString *attr = [[NSAttributedString alloc] initWithString:fullText attributes:@{NSFontAttributeName: useFont}];
        NSTextStorage *ts = [[NSTextStorage alloc] initWithAttributedString:attr];
        NSLayoutManager *lm = [[NSLayoutManager alloc] init];
        NSTextContainer *tc = [[NSTextContainer alloc] initWithSize:CGSizeMake(rect.size.width, CGFLOAT_MAX)];
        tc.lineFragmentPadding = 0.0;
        [lm addTextContainer:tc];
        [ts addLayoutManager:lm];
        [lm ensureLayoutForTextContainer:tc];

        CGRect used = [lm usedRectForTextContainer:tc];
        NSRange glyphRange = [lm glyphRangeForCharacterRange:NSMakeRange(hit.location, effLen) actualCharacterRange:NULL];
        CGRect matchBox = [lm boundingRectForGlyphRange:glyphRange inTextContainer:tc];

        if (used.size.height > 10.0 && !CGRectIsEmpty(matchBox)) {
            CGFloat scaleY = rect.size.height / used.size.height;
            CGFloat yOff = matchBox.origin.y * scaleY;
            CGFloat sliceH = fmax(22.0, fmin(rect.size.height - yOff, matchBox.size.height * scaleY));
            rect.origin.y += yOff;
            rect.size.height = sliceH;
            return @[[NSValue valueWithCGRect:rect]];
        }

        CGFloat startRatio = (CGFloat)hit.location / (CGFloat)fullText.length;
        CGFloat spanRatio = (CGFloat)MAX(effLen, (NSUInteger)16) / (CGFloat)fullText.length;
        CGFloat yOff = rect.size.height * startRatio;
        CGFloat sliceH = fmax(22.0, fmin(rect.size.height - yOff, rect.size.height * spanRatio + 4.0));
        rect.origin.y += yOff;
        rect.size.height = sliceH;
    }
    return @[[NSValue valueWithCGRect:rect]];
}

- (NSArray<NSValue *> *)findHighlightLineRectsInView:(UIView *)view window:(UIWindow *)win fullChunk:(NSString *)chunk n1:(NSString *)n1 n2:(NSString *)n2 hostView:(UIView * __autoreleasing *)outHost {
    if (view.hidden || view.alpha < 0.01) return @[];
    if ([view isKindOfClass:[UITabBar class]] ||
        [view isKindOfClass:[UINavigationBar class]] ||
        [view isKindOfClass:[UIVisualEffectView class]]) return @[];

    CGRect screenRect = [view convertRect:view.bounds toView:win];
    if (!CGRectIsEmpty(screenRect) && !CGRectIntersectsRect(screenRect, win.bounds)) return @[];

    if ([view isKindOfClass:[UILabel class]]) {
        NSString *t = ((UILabel *)view).text ?: ((UILabel *)view).attributedText.string;
        if (t.length >= 2) {
            NSRange hit = [t rangeOfString:chunk options:NSCaseInsensitiveSearch];
            if (hit.location == NSNotFound && n1.length >= 2) hit = [t rangeOfString:n1 options:NSCaseInsensitiveSearch];
            if (hit.location == NSNotFound && n2.length >= 6) hit = [t rangeOfString:n2 options:NSCaseInsensitiveSearch];
            if (hit.location != NSNotFound) {
                if (outHost) *outHost = [self enclosingScrollViewForView:view] ?: self.overlayWindow.rootViewController.view;
                NSArray<NSValue *> *exact = [self exactLineRectsForLabel:(UILabel *)view matchRange:hit chunkLength:chunk.length];
                if (exact.count > 0) return exact;
                CGRect r = [view convertRect:view.bounds toView:self.overlayWindow];
                return [self cleanBandRectForRect:r matchRange:hit inText:t chunkLength:chunk.length font:((UILabel *)view).font];
            }
        }
    } else if ([view isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)view;
        NSString *t = tv.text ?: tv.attributedText.string;
        NSRange hit = [t rangeOfString:chunk options:NSCaseInsensitiveSearch];
        if (hit.location == NSNotFound && n1.length >= 2) hit = [t rangeOfString:n1 options:NSCaseInsensitiveSearch];
        if (hit.location == NSNotFound && n2.length >= 6) hit = [t rangeOfString:n2 options:NSCaseInsensitiveSearch];
        if (hit.location != NSNotFound) {
            if (outHost) *outHost = [self enclosingScrollViewForView:tv] ?: tv;
            NSUInteger len = (hit.length >= chunk.length) ? hit.length : MIN(chunk.length, t.length - hit.location);
            UITextPosition *p1 = [tv positionFromPosition:tv.beginningOfDocument offset:hit.location];
            UITextPosition *p2 = [tv positionFromPosition:p1 offset:len];
            if (p1 && p2) {
                UITextRange *tr = [tv textRangeFromPosition:p1 toPosition:p2];
                NSArray<UITextSelectionRect *> *sels = [tv selectionRectsForRange:tr];
                NSMutableArray<NSValue *> *lines = [NSMutableArray array];
                for (UITextSelectionRect *sr in sels) {
                    if (!CGRectIsEmpty(sr.rect) && sr.rect.size.width > 2 && sr.rect.size.height > 2) {
                        CGRect conv = [tv convertRect:sr.rect toView:self.overlayWindow];
                        [lines addObject:[NSValue valueWithCGRect:conv]];
                    }
                }
                if (lines.count > 0) return lines;
                CGRect r1 = [tv firstRectForRange:tr];
                if (!CGRectIsEmpty(r1) && !CGRectIsNull(r1)) {
                    return @[[NSValue valueWithCGRect:[tv convertRect:r1 toView:self.overlayWindow]]];
                }
            }
            CGRect r = [tv convertRect:tv.bounds toView:self.overlayWindow];
            return [self cleanBandRectForRect:r matchRange:hit inText:t chunkLength:chunk.length font:tv.font];
        }
    } else {
        NSArray *elems = view.accessibilityElements;
        if ([elems isKindOfClass:[NSArray class]]) {
            for (id el in elems) {
                if ([el respondsToSelector:@selector(accessibilityLabel)] && [el respondsToSelector:@selector(accessibilityFrame)]) {
                    NSString *acc = [el accessibilityLabel];
                    if (acc.length >= 2) {
                        NSRange hit = [acc rangeOfString:chunk options:NSCaseInsensitiveSearch];
                        if (hit.location == NSNotFound && n1.length >= 2) hit = [acc rangeOfString:n1 options:NSCaseInsensitiveSearch];
                        if (hit.location == NSNotFound && n2.length >= 6) hit = [acc rangeOfString:n2 options:NSCaseInsensitiveSearch];
                        if (hit.location != NSNotFound) {
                            CGRect accFrame = [el accessibilityFrame];
                            if (!CGRectIsEmpty(accFrame)) {
                                if (outHost) *outHost = [self enclosingScrollViewForView:view] ?: view;
                                CGRect ovRect = [self.overlayWindow convertRect:accFrame fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
                                return [self cleanBandRectForRect:ovRect matchRange:hit inText:acc chunkLength:chunk.length font:[self detectedReaderFontFromView:view]];
                            }
                        }
                    }
                }
            }
        }
        NSString *acc = view.accessibilityLabel;
        if (acc.length >= 2) {
            NSRange hit = [acc rangeOfString:chunk options:NSCaseInsensitiveSearch];
            if (hit.location == NSNotFound && n1.length >= 2) hit = [acc rangeOfString:n1 options:NSCaseInsensitiveSearch];
            if (hit.location == NSNotFound && n2.length >= 6) hit = [acc rangeOfString:n2 options:NSCaseInsensitiveSearch];
            if (hit.location != NSNotFound) {
                if (outHost) *outHost = [self enclosingScrollViewForView:view] ?: self.overlayWindow.rootViewController.view;
                CGRect r = [view convertRect:view.bounds toView:self.overlayWindow];
                return [self cleanBandRectForRect:r matchRange:hit inText:acc chunkLength:chunk.length font:[self detectedReaderFontFromView:view]];
            }
        }
    }

    for (UIView *sub in view.subviews) {
        NSArray<NSValue *> *lines = [self findHighlightLineRectsInView:sub window:win fullChunk:chunk n1:n1 n2:n2 hostView:outHost];
        if (lines.count > 0) return lines;
    }
    return @[];
}

- (void)updateHighlightSweepProgress {
    if (!self.highlightEnabled || self.isPaused || !self.isPlaying || self.highlightLineRects.count == 0) return;
    CGFloat progress = 0.0;
    NSTimeInterval dur = [self currentPlaybackDuration];
    if (dur > 0.1) {
        progress = fmax(0.0, fmin(1.0, [self currentPlaybackElapsed] / dur));
    } else if (self.chunkSpeakStartTime && self.chunkEstimatedDuration > 0.1) {
        NSTimeInterval elapsed = [[NSDate date] timeIntervalSinceDate:self.chunkSpeakStartTime];
        progress = fmax(0.0, fmin(1.0, elapsed / self.chunkEstimatedDuration));
    }

    CGFloat totalW = 0.0;
    for (NSValue *v in self.highlightLineRects) totalW += v.CGRectValue.size.width;
    if (totalW <= 1.0) return;

    CGFloat coveredW = totalW * progress;
    CGFloat accW = 0.0;
    for (NSUInteger i = 0; i < self.highlightLineRects.count && i < self.highlightProgressViews.count; i++) {
        CGRect r = self.highlightLineRects[i].CGRectValue;
        UIView *progView = self.highlightProgressViews[i];
        CGFloat lineProgW = 0.0;
        if (coveredW >= accW + r.size.width) {
            lineProgW = r.size.width;
        } else if (coveredW > accW) {
            lineProgW = coveredW - accW;
        }
        progView.frame = CGRectMake(0, 0, lineProgW, r.size.height);
        accW += r.size.width;
    }
}

- (void)highlightChunkInReader:(NSString *)chunkText {
    if (!self.highlightEnabled || self.isInBackground || chunkText.length < 2) return;
    UIWindow *appWin = [self appContentWindow];
    if (!appWin) return;
    UIViewController *topVC = [self topViewControllerFrom:appWin.rootViewController];
    UIView *root = topVC.view ?: appWin;

    NSString *n1 = [chunkText substringToIndex:MIN((NSUInteger)22, chunkText.length)];
    NSString *n2 = (chunkText.length > 22) ? [chunkText substringWithRange:NSMakeRange(6, MIN((NSUInteger)16, chunkText.length - 6))] : n1;

    UIView *hostView = nil;
    NSArray<NSValue *> *ovRects = [self findHighlightLineRectsInView:root window:appWin fullChunk:chunkText n1:n1 n2:n2 hostView:&hostView];
    if (ovRects.count > 0) {
        UIView *dest = hostView ?: self.overlayWindow.rootViewController.view;
        CGRect unionRect = CGRectNull;
        NSMutableArray<NSValue *> *destRects = [NSMutableArray arrayWithCapacity:ovRects.count];
        for (NSValue *val in ovRects) {
            CGRect rOv = val.CGRectValue;
            CGRect rDest = (dest == self.overlayWindow.rootViewController.view) ? rOv : [dest convertRect:rOv fromView:self.overlayWindow];
            CGRect padded = CGRectInset(rDest, -2, -1);
            [destRects addObject:[NSValue valueWithCGRect:padded]];
            unionRect = CGRectIsNull(unionRect) ? padded : CGRectUnion(unionRect, padded);
        }
        if (CGRectIsEmpty(unionRect) || unionRect.size.height >= self.overlayWindow.bounds.size.height * 0.7) {
            [self clearHighlightInReader];
            return;
        }
        if (self.readerHighlightView.superview != dest) {
            [self.readerHighlightView removeFromSuperview];
            [dest addSubview:self.readerHighlightView];
        }
        self.readerHighlightView.frame = unionRect;
        self.readerHighlightView.hidden = NO;

        // Clear old pills and create per-line pills + progress sweep layers
        for (UIView *pv in self.highlightPillViews) [pv removeFromSuperview];
        [self.highlightPillViews removeAllObjects];
        [self.highlightProgressViews removeAllObjects];

        NSMutableArray<NSValue *> *localRects = [NSMutableArray arrayWithCapacity:destRects.count];
        for (NSValue *val in destRects) {
            CGRect r = val.CGRectValue;
            CGRect local = CGRectMake(r.origin.x - unionRect.origin.x, r.origin.y - unionRect.origin.y, r.size.width, r.size.height);
            [localRects addObject:[NSValue valueWithCGRect:local]];

            UIView *pill = [[UIView alloc] initWithFrame:local];
            pill.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.12];
            pill.layer.cornerRadius = 4.0;
            pill.clipsToBounds = YES;
            pill.alpha = 0.0;

            UIView *prog = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, local.size.height)];
            prog.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.24];
            [pill addSubview:prog];

            [self.readerHighlightView addSubview:pill];
            [self.highlightPillViews addObject:pill];
            [self.highlightProgressViews addObject:prog];
        }
        self.highlightLineRects = localRects;
        self.chunkSpeakStartTime = [NSDate date];
        self.chunkEstimatedDuration = fmax(0.8, (CGFloat)chunkText.length / (14.5 * fmax(0.5, self.speedMultiplier)));

        [UIView animateWithDuration:0.16 animations:^{
            for (UIView *pv in self.highlightPillViews) pv.alpha = 1.0;
        }];

        [self.highlightSweepTimer invalidate];
        __weak typeof(self) weakSelf = self;
        self.highlightSweepTimer = [NSTimer scheduledTimerWithTimeInterval:0.05 repeats:YES block:^(NSTimer *t) {
            if (!weakSelf || !weakSelf.isPlaying || weakSelf.isPaused) {
                [t invalidate];
                weakSelf.highlightSweepTimer = nil;
                return;
            }
            [weakSelf updateHighlightSweepProgress];
        }];
        [[NSRunLoop mainRunLoop] addTimer:self.highlightSweepTimer forMode:NSRunLoopCommonModes];
        return;
    }
    self.readerHighlightView.hidden = YES;

    // Fallback: WKWebView
    NSMutableArray<WKWebView *> *wvs = [NSMutableArray array];
    [self findWebViewsInView:root out:wvs];
    if (wvs.count == 0) return;

    NSString *needle = [[chunkText substringToIndex:MIN((NSUInteger)48, chunkText.length)]
                        stringByReplacingOccurrencesOfString:@"\\" withString:@"\\\\"];
    needle = [needle stringByReplacingOccurrencesOfString:@"'" withString:@"\\'"];
    needle = [needle stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    NSInteger sentLen = (NSInteger)chunkText.length;

    NSString *js = [NSString stringWithFormat:
        @"(function(){try{"
        "var old=document.querySelectorAll('.vs-tts-hl');"
        "for(var i=0;i<old.length;i++){var p=old[i].parentNode;if(p){p.replaceChild(document.createTextNode(old[i].textContent),old[i]);p.normalize();}}"
        "var n='%@';if(!n)return;"
        "var w=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT,null,false);"
        "var node;while((node=w.nextNode())){"
        "var t=node.nodeValue||'';var idx=t.indexOf(n);"
        "if(idx!==-1){"
        "var r=document.createRange();"
        "r.setStart(node,idx);r.setEnd(node,Math.min(t.length,idx+%ld));"
        "var sp=document.createElement('span');sp.className='vs-tts-hl';"
        "sp.style.background='rgba(255,59,48,0.28)';sp.style.borderRadius='4px';"
        "r.surroundContents(sp);"
        "sp.scrollIntoView({behavior:'smooth',block:'center'});"
        "break;}}}catch(e){}})()", needle, (long)sentLen];
    WKWebView *bestWV = nil;
    CGFloat bestArea = 0;
    for (WKWebView *wv in wvs) {
        CGFloat area = wv.bounds.size.width * wv.bounds.size.height;
        if (area > bestArea) { bestArea = area; bestWV = wv; }
    }
    if (bestWV) [bestWV evaluateJavaScript:js completionHandler:nil];
}

- (void)clearHighlightInReader {
    [self.highlightSweepTimer invalidate];
    self.highlightSweepTimer = nil;
    self.highlightLineRects = nil;
    for (UIView *pv in self.highlightPillViews) [pv removeFromSuperview];
    [self.highlightPillViews removeAllObjects];
    [self.highlightProgressViews removeAllObjects];

    self.readerHighlightView.hidden = YES;
    self.readerHighlightView.frame = CGRectZero;
    [self.readerHighlightView removeFromSuperview];

    UIWindow *appWin = [self appContentWindow];
    UIViewController *topVC = [self topViewControllerFrom:appWin.rootViewController];
    UIView *root = topVC.view ?: appWin;

    NSMutableArray<WKWebView *> *wvs = [NSMutableArray array];
    [self findWebViewsInView:root out:wvs];
    NSString *js = @"document.querySelectorAll('.vs-tts-hl').forEach(function(e){var p=e.parentNode;if(p){p.replaceChild(document.createTextNode(e.textContent),e);p.normalize();}});";
    for (WKWebView *wv in wvs) {
        [wv evaluateJavaScript:js completionHandler:nil];
    }
}

- (void)toggleExpandPlayerTapped {
    self.isExpanded = !self.isExpanded;
    [self.expandBtn setTitle:(self.isExpanded ? @"⤡" : @"⤢") forState:UIControlStateNormal];
    CGFloat targetH = self.isExpanded ? 240.0 : 132.0;
    CGRect f = self.miniPlayer.frame;
    CGFloat delta = targetH - f.size.height;
    f.size.height = targetH;
    f.origin.y = MAX(44.0, MIN(f.origin.y - delta, self.miniPlayer.superview.bounds.size.height - targetH - 16.0));

    if (self.isExpanded) self.expandedPanel.hidden = NO;
    [UIView animateWithDuration:0.25 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0.4 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self.miniPlayer.frame = f;
        self.expandedPanel.alpha = self.isExpanded ? 1.0 : 0.0;
    } completion:^(BOOL finished) {
        if (!self.isExpanded) self.expandedPanel.hidden = YES;
    }];
}

- (void)pitchChanged:(UISlider *)sender {
    self.pitchMultiplier = sender.value;
    BOOL en = [self isEnglishUI];
    self.pitchLabel.text = [NSString stringWithFormat:(en ? @"🎵 Pitch: %.2fx" : @"🎵 Cao độ: %.2fx"), self.pitchMultiplier];
    if (self.ttsPitchNode) {
        self.ttsPitchNode.pitch = 1200.0f * log2f(MAX(0.5f, self.pitchMultiplier));
    }
}

- (void)extraSliderChanged:(UISlider *)sender {
    if (self.bgTheme > 0) {
        self.rainVolume = sender.value / 150.0f;
        [[NSUserDefaults standardUserDefaults] setFloat:self.rainVolume forKey:@"VSToolsBgVol"];
        if (self.keepAlivePlayer) self.keepAlivePlayer.volume = self.rainVolume;
        if (self.customBgPlayer) self.customBgPlayer.volume = self.rainVolume;
        self.extraLabel.text = [NSString stringWithFormat:@"🎵 Nhạc: %d%%", (int)llroundf(self.rainVolume * 100.0f)];
    } else {
        self.scrollSpeed = sender.value;
        self.extraLabel.text = [NSString stringWithFormat:@"📜 Cuộn: %dpx/s", (int)llroundf(self.scrollSpeed)];
    }
}

- (void)ensureKeepAlivePlayer {
    if (self.bgTheme == 20) {
        if (self.customBgPlayer) {
            self.customBgPlayer.volume = self.rainVolume;
            [self.customBgPlayer play];
            return;
        }
        NSString *savedUrl = [[NSUserDefaults standardUserDefaults] stringForKey:@"VSToolsCustomBgUrl"];
        NSURL *url = savedUrl.length ? [NSURL URLWithString:savedUrl] : nil;
        if (url) {
            self.customBgPlayer = [AVPlayer playerWithURL:url];
            self.customBgPlayer.volume = self.rainVolume;
            self.customBgPlayer.actionAtItemEnd = AVPlayerActionAtItemEndNone;
            [self.customBgPlayer play];
            return;
        }
    }
    if (self.keepAlivePlayer) {
        self.keepAlivePlayer.volume = (self.bgTheme >= 1 && self.bgTheme <= 19) ? self.rainVolume : 0.001f;
        if (!self.keepAlivePlayer.isPlaying) [self.keepAlivePlayer play];
        return;
    }
    NSInteger synthTheme = (self.bgTheme >= 1 && self.bgTheme <= 19) ? self.bgTheme : 1;
    NSData *wav = vs_generate_ambient_wav(synthTheme);
    self.keepAlivePlayer = [[AVAudioPlayer alloc] initWithData:wav error:nil];
    if (self.keepAlivePlayer) {
        self.keepAlivePlayer.numberOfLoops = -1;
        self.keepAlivePlayer.volume = (self.bgTheme >= 1 && self.bgTheme <= 19) ? self.rainVolume : 0.001f;
        [self.keepAlivePlayer prepareToPlay];
        [self.keepAlivePlayer play];
    }
}

- (void)stopKeepAlivePlayer {
    if (self.keepAlivePlayer) {
        [self.keepAlivePlayer stop];
        self.keepAlivePlayer = nil;
    }
    if (self.customBgPlayer) {
        [self.customBgPlayer pause];
        self.customBgPlayer = nil;
    }
}

- (NSString *)bgThemeShortTitle:(NSInteger)tid {
    NSArray<NSString *> *titles = @[
        @"🎵 Nhạc ▾", @"🌧 Mưa ▾", @"⛈ Mưa Xa", @"🍃 Lá Tre", @"🌊 Sóng ▾",
        @"🏞 Suối ▾", @"🔥 Lửa ▾", @"🌲 Rừng ▾", @"💨 Gió ▾", @"🌌 Nâu ▾",
        @"🎹 Piano ▾", @"☕ Lo-fi ▾", @"🌆 Phố Mưa", @"🌠 Space ▾", @"✨ Hộp Nhạc",
        @"🛌 432Hz ▾", @"🎧 Alpha", @"🌸 Xuân ▾", @"🍂 Thu ▾", @"❄️ Tuyết ▾", @"🔗 Nhạc ▾"
    ];
    if (tid >= 0 && tid < (NSInteger)titles.count) return titles[tid];
    return @"🎵 Nhạc ▾";
}

- (void)syncBgThemeUI {
    if (!self.bgThemeBtn || !self.extraLabel || !self.extraSlider) return;
    BOOL en = [self isEnglishUI];
    if (self.bgTheme > 0) {
        self.bgThemeBtn.backgroundColor = [[UIColor systemTealColor] colorWithAlphaComponent:0.42];
        [self.bgThemeBtn setTitle:[self bgThemeShortTitle:self.bgTheme] forState:UIControlStateNormal];
        self.extraLabel.text = [NSString stringWithFormat:(en ? @"🎵 Music: %d%%" : @"🎵 Nhạc: %d%%"), (int)llroundf(self.rainVolume * 100.0f)];
        self.extraSlider.value = MIN(120.0f, MAX(10.0f, self.rainVolume * 150.0f));
    } else {
        self.bgThemeBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.10];
        [self.bgThemeBtn setTitle:(en ? @"🎵 Music" : @"🎵 Nhạc") forState:UIControlStateNormal];
        self.extraLabel.text = [NSString stringWithFormat:(en ? @"📜 Scroll: %dpx/s" : @"📜 Cuộn: %dpx/s"), (int)llroundf(self.scrollSpeed)];
        self.extraSlider.value = self.scrollSpeed;
    }
}

- (void)selectBgTheme:(NSInteger)theme label:(NSString *)shortLabel {
    self.bgTheme = theme;
    [[NSUserDefaults standardUserDefaults] setInteger:theme forKey:@"VSToolsBgTheme"];
    if (self.customBgPlayer) { [self.customBgPlayer pause]; self.customBgPlayer = nil; }
    if (self.keepAlivePlayer) { [self.keepAlivePlayer stop]; self.keepAlivePlayer = nil; }

    [self ensureKeepAlivePlayer];
    [self syncBgThemeUI];
}

- (void)promptCustomBgUrl {
    UIViewController *presenter = self.overlayWindow.rootViewController;
    if (!presenter) return;
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Link Nhạc Nền MP3"
                                                                   message:@"Dán link .mp3 hoặc stream nhạc không lời:"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"https://.../ambient.mp3";
        tf.text = [[NSUserDefaults standardUserDefaults] stringForKey:@"VSToolsCustomBgUrl"] ?: @"";
        tf.keyboardType = UIKeyboardTypeURL;
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"Phát" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *u = [ac.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSURL *url = [NSURL URLWithString:u];
        if (!url) return;
        [[NSUserDefaults standardUserDefaults] setObject:u forKey:@"VSToolsCustomBgUrl"];
        if (self.keepAlivePlayer) { [self.keepAlivePlayer stop]; self.keepAlivePlayer = nil; }
        self.bgTheme = 20;
        [[NSUserDefaults standardUserDefaults] setInteger:20 forKey:@"VSToolsBgTheme"];
        self.customBgPlayer = [AVPlayer playerWithURL:url];
        self.customBgPlayer.volume = self.rainVolume;
        self.customBgPlayer.actionAtItemEnd = AVPlayerActionAtItemEndNone;
        [[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification
                                                          object:self.customBgPlayer.currentItem
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification *n) {
            [self.customBgPlayer seekToTime:kCMTimeZero];
            [self.customBgPlayer play];
        }];
        [self.customBgPlayer play];
        self.bgThemeBtn.backgroundColor = [[UIColor systemTealColor] colorWithAlphaComponent:0.42];
        [self.bgThemeBtn setTitle:@"🔗 Nhạc ▾" forState:UIControlStateNormal];
        self.extraLabel.text = [NSString stringWithFormat:@"🎵 Nhạc: %d%%", (int)llroundf(self.rainVolume * 100.0f)];
        self.extraSlider.value = MIN(120.0f, MAX(10.0f, self.rainVolume * 150.0f));
    }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:nil]];
    [presenter presentViewController:ac animated:YES completion:nil];
}

- (void)showBgThemeSheet {
    UIViewController *presenter = self.overlayWindow.rootViewController;
    if (!presenter) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Chọn Nhạc Nền Chill (19 Theme)"
                                                                   message:@"Tổng hợp mượt trong RAM · Tự đồng bộ khi mở app"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray<NSArray *> *themes = @[
        @[@0,  @"Tắt nhạc nền", @"🎵 Nhạc ▾"],
        @[@1,  @"🌧 Mưa Anime (Đêm nhẹ)", @"🌧 Mưa ▾"],
        @[@2,  @"⛈ Mưa Rào Xa (Mái tôn êm)", @"⛈ Mưa Xa"],
        @[@3,  @"🍃 Mưa Rơi Lá Tre", @"🍃 Lá Tre"],
        @[@4,  @"🌊 Sóng Biển Đêm", @"🌊 Sóng ▾"],
        @[@5,  @"🏞 Suối Chảy Róc Rách", @"🏞 Suối ▾"],
        @[@6,  @"🔥 Lò Sưởi Ấm", @"🔥 Lửa ▾"],
        @[@7,  @"🌲 Rừng Đêm (Dế & Gió)", @"🌲 Rừng ▾"],
        @[@8,  @"💨 Gió Núi Mùa Thu", @"💨 Gió ▾"],
        @[@9,  @"🌌 Brown Noise (Ngủ sâu)", @"🌌 Nâu ▾"],
        @[@10, @"🎹 Piano Đêm Khuya (Rhodes)", @"🎹 Piano ▾"],
        @[@11, @"☕ Lo-fi Quán Đêm (Vinyl)", @"☕ Lo-fi ▾"],
        @[@12, @"🌆 Thành Phố Mưa Đêm (Lo-fi + Mưa)", @"🌆 Phố Mưa"],
        @[@13, @"🌠 Vũ Trụ Tĩnh Lặng (Space)", @"🌠 Space ▾"],
        @[@14, @"✨ Sao Băng (Music Box Ru Ngủ)", @"✨ Hộp Nhạc"],
        @[@15, @"🛌 Ru Ngủ 432Hz (Delta Calm)", @"🛌 432Hz ▾"],
        @[@16, @"🎧 Binaural Thư Giãn (10Hz)", @"🎧 Alpha"],
        @[@17, @"🌸 Xuân Nhật Anime (Warm)", @"🌸 Xuân ▾"],
        @[@18, @"🍂 Thu Vàng Hoài Niệm", @"🍂 Thu ▾"],
        @[@19, @"❄️ Đêm Đông Tuyết Rơi", @"❄️ Tuyết ▾"],
    ];
    for (NSArray *t in themes) {
        NSInteger tid = [t[0] integerValue];
        NSString *mark = (self.bgTheme == tid) ? @"✓ " : @"";
        [sheet addAction:[UIAlertAction actionWithTitle:[mark stringByAppendingString:t[1]] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self selectBgTheme:tid label:t[2]];
        }]];
    }
    NSString *cMark = (self.bgTheme == 20) ? @"✓ " : @"";
    [sheet addAction:[UIAlertAction actionWithTitle:[cMark stringByAppendingString:@"🔗 Nhập Link MP3 Riêng..."] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self promptCustomBgUrl];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Đóng" style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController && self.bgThemeBtn) {
        sheet.popoverPresentationController.sourceView = self.bgThemeBtn;
        sheet.popoverPresentationController.sourceRect = self.bgThemeBtn.bounds;
    }
    [presenter presentViewController:sheet animated:YES completion:nil];
}

- (void)cycleNetModeTapped {
    self.netMode = (self.netMode + 1) % 3;
    [[NSUserDefaults standardUserDefaults] setInteger:self.netMode forKey:@"VSToolsNetMode"];
    NSString *netTitle = (self.netMode == 0) ? @"📡 WiFi" : (self.netMode == 1) ? @"📡 4G" : @"📡 Off";
    [self.netBtn setTitle:netTitle forState:UIControlStateNormal];
}

- (void)setSyncedLanguage:(NSString *)lang {
    NSString *target = [lang isEqualToString:@"en"] ? @"en" : @"vi";
    self.ttsLang = target;
    self.uiLang = target;
    [[NSUserDefaults standardUserDefaults] setObject:target forKey:@"VSToolsLang"];
    [[NSUserDefaults standardUserDefaults] setObject:target forKey:@"VSToolsUILang"];
    [self refreshUILanguageLabels];
    [self.audioCache removeAllObjects];
    if (self.chunks.count > 0 && self.isPlaying && !self.isPaused) {
        [self stopAudioOnly];
        [self playCurrentChunk];
    } else if (self.chunks.count > 0) {
        [self updateMiniPlayerUIWithState:(self.isPaused ? @"Tạm dừng" : @"Đang đọc")
                                 dotColor:(self.isPaused ? [UIColor systemOrangeColor] : [UIColor systemGreenColor])];
    } else {
        self.statusLabel.text = [target isEqualToString:@"en"] ? @"TTS Ready" : @"TTS Sẵn Sàng";
    }
}

- (void)toggleLangTapped {
    NSString *nextLang = [self.ttsLang isEqualToString:@"en"] ? @"vi" : @"en";
    [self setSyncedLanguage:nextLang];
}



- (void)stopAutoScroll {
    self.autoScrollEnabled = NO;
    self.cachedScrollView = nil;
    if (self.scrollLink) {
        [self.scrollLink invalidate];
        self.scrollLink = nil;
    }
    self.scrollBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.10];
}

- (void)toggleAutoScrollTapped {
    if (self.autoScrollEnabled) {
        [self stopAutoScroll];
        return;
    }
    UIWindow *appWin = [self appContentWindow];
    UIViewController *topVC = [self topViewControllerFrom:appWin.rootViewController];
    NSMutableArray<UIScrollView *> *scrolls = [NSMutableArray array];
    [self findScrollViewsInView:(topVC.view ?: appWin) out:scrolls];
    UIScrollView *best = nil; CGFloat bestArea = 0;
    for (UIScrollView *sv in scrolls) {
        CGFloat area = sv.bounds.size.width * sv.bounds.size.height;
        if (area > bestArea && sv.contentSize.height > sv.bounds.size.height + 20) {
            bestArea = area; best = sv;
        }
    }
    if (!best) return;
    self.cachedScrollView = best;
    self.autoScrollEnabled = YES;
    self.lastScrollTs = 0;
    self.scrollLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(onScrollTick:)];
    if (@available(iOS 15.0, *)) {
        self.scrollLink.preferredFrameRateRange = CAFrameRateRangeMake(20, 30, 30);
    }
    [self.scrollLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    self.scrollBtn.backgroundColor = [[UIColor systemGreenColor] colorWithAlphaComponent:0.42];
}

- (void)onScrollTick:(CADisplayLink *)link {
    if (!self.autoScrollEnabled || self.isInBackground) return;
    UIScrollView *best = self.cachedScrollView;
    if (!best || !best.window) { [self stopAutoScroll]; return; }
    if (self.lastScrollTs == 0) { self.lastScrollTs = link.timestamp; return; }
    CFTimeInterval dt = link.timestamp - self.lastScrollTs;
    self.lastScrollTs = link.timestamp;
    if (dt <= 0 || dt > 0.2) return;

    CGFloat maxY = MAX(0, best.contentSize.height - best.bounds.size.height);
    CGFloat nextY = best.contentOffset.y + (self.scrollSpeed * (CGFloat)dt);
    if (nextY >= maxY) {
        [best setContentOffset:CGPointMake(best.contentOffset.x, maxY) animated:NO];
        [self stopAutoScroll];
    } else {
        [best setContentOffset:CGPointMake(best.contentOffset.x, nextY) animated:NO];
    }
}

#pragma mark - Cache & Menu

- (void)triggerRefreshInView:(UIView *)view {
    if ([view isKindOfClass:[UIScrollView class]]) {
        UIScrollView *sv = (UIScrollView *)view;
        if (sv.refreshControl) {
            [sv.refreshControl beginRefreshing];
            [sv.refreshControl sendActionsForControlEvents:UIControlEventValueChanged];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [sv.refreshControl endRefreshing];
            });
        }
    }
    for (UIView *sub in view.subviews) {
        [self triggerRefreshInView:sub];
    }
}

- (void)reloadCurrentScreenKeepingCache:(void (^)(void))done {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplication *app = [UIApplication sharedApplication];
        UIWindowScene *ws = [self activeWindowScene];
        if (ws) {
            [[NSNotificationCenter defaultCenter] postNotificationName:UISceneWillEnterForegroundNotification object:ws];
            [[NSNotificationCenter defaultCenter] postNotificationName:UISceneDidActivateNotification object:ws];
        }
        [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillEnterForegroundNotification object:app];
        [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:app];

        UIWindow *appWin = [self appContentWindow];
        UIViewController *topVC = [self topViewControllerFrom:appWin.rootViewController];
        if (topVC.view) {
            [self triggerRefreshInView:topVC.view];
            [topVC viewWillAppear:NO];
            [topVC viewDidAppear:NO];
        }
        if (done) done();
    });
}

- (void)flushCacheAndRefreshUI:(void (^)(void))done {
    [[NSURLCache sharedURLCache] removeAllCachedResponses];
    NSSet *cacheTypes = [NSSet setWithArray:@[WKWebsiteDataTypeMemoryCache, WKWebsiteDataTypeDiskCache]];
    [[WKWebsiteDataStore defaultDataStore] removeDataOfTypes:cacheTypes
                                               modifiedSince:[NSDate distantPast]
                                           completionHandler:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidReceiveMemoryWarningNotification
                                                                object:[UIApplication sharedApplication]];
            if (done) done();
        });
    }];
}

- (void)showToast:(NSString *)msg {
    UIViewController *presenter = self.overlayWindow.rootViewController;
    if (!presenter) return;
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"VietSource Tools" message:msg preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [presenter presentViewController:ac animated:YES completion:nil];
}

- (void)showMenu {
    UIViewController *presenter = self.overlayWindow.rootViewController;
    if (!presenter) return;
    BOOL en = [self isEnglishUI];

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"VietSource Tools"
                                                                   message:(en ? @"TTS Mini Player & Reader Utilities" : @"Mini Player TTS & Tiện ích nhanh")
                                                            preferredStyle:UIAlertControllerStyleActionSheet];

    BOOL hasActiveSession = (self.isPlaying || self.chunks.count > 0);
    if (!self.miniPlayer.hidden) {
        [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"🔽 Minimize Mini Player (Keep Playing)" : @"🔽 Ẩn tạm Mini Player (Vẫn đọc)") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self minimizePlayerTapped];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"⏹ Close TTS Mini Player" : @"⏹ Đóng Mini Player TTS") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
            [self stopAndHidePlayer];
        }]];
    } else if (hasActiveSession) {
        [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"🔼 Show TTS Mini Player" : @"🔼 Hiện Mini Player TTS") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self showMiniPlayerAnimated];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"⏹ Stop & Close TTS" : @"⏹ Dừng & Đóng TTS") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
            [self stopAndHidePlayer];
        }]];
    } else {
        [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"🔊 Read Page (Open TTS Mini Player)" : @"🔊 Đọc truyện chữ (Mở Mini Player)") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self extractVisibleTextWithCompletion:^(NSString *text, NSString *debugInfo) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [self startTTSWithText:text debugInfo:debugInfo];
                });
            }];
        }]];
    }

    NSString *netLabel = en
        ? ((self.netMode == 0) ? @"📡 Network: Wi-Fi Only (4G → Offline)" : (self.netMode == 1) ? @"📡 Network: Always Online (Wi-Fi + 4G)" : @"📡 Network: Offline Only")
        : ((self.netMode == 0) ? @"📡 Chế độ mạng: Chỉ Wi-Fi (4G → Offline)" : (self.netMode == 1) ? @"📡 Chế độ mạng: Luôn Online (Wi-Fi + 4G)" : @"📡 Chế độ mạng: Chỉ Offline (0% Data / Ngủ)");
    [sheet addAction:[UIAlertAction actionWithTitle:netLabel style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.netMode = (self.netMode + 1) % 3;
        [[NSUserDefaults standardUserDefaults] setInteger:self.netMode forKey:@"VSToolsNetMode"];
        NSString *desc = en
            ? ((self.netMode == 0) ? @"Use Online TTS on Wi-Fi only; auto switch to Offline on Cellular." : (self.netMode == 1) ? @"Use Online TTS on both Wi-Fi and Cellular." : @"Offline TTS only (0% Data).")
            : ((self.netMode == 0) ? @"Chỉ dùng giọng Online (Google) khi có Wi-Fi. Khi dùng 4G sẽ tự chuyển sang giọng iOS Offline." : (self.netMode == 1) ? @"Luôn dùng giọng Online (Google) trên cả Wi-Fi và 4G." : @"Chỉ dùng giọng iOS Offline (0% Data, tiết kiệm pin khi ngủ).");
        [self showToast:desc];
    }]];

    NSString *fbLabel = en
        ? (self.fallbackToOfflineEnabled ? @"🛡 Fallback to Offline on Error: ON" : @"🛡 Fallback to Offline on Error: OFF")
        : (self.fallbackToOfflineEnabled ? @"🛡 Dự phòng giọng iOS khi lag: BẬT" : @"🛡 Dự phòng giọng iOS khi lag: TẮT");
    [sheet addAction:[UIAlertAction actionWithTitle:fbLabel style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.fallbackToOfflineEnabled = !self.fallbackToOfflineEnabled;
        [[NSUserDefaults standardUserDefaults] setBool:self.fallbackToOfflineEnabled forKey:@"VSToolsFallbackOffline"];
        [self showToast:(self.fallbackToOfflineEnabled
            ? (en ? @"Fallback ON: switches to iOS voice when Google TTS fails." : @"Đã BẬT: tự chuyển sang giọng iOS nếu Google TTS lỗi mạng.")
            : (en ? @"Fallback OFF: retries Google TTS instead of switching voice." : @"Đã TẮT: giữ nguyên giọng Google và tự thử lại khi mạng lag."))];
    }]];

    NSString *scrLabel = en
        ? (self.keepScreenOn ? @"☀️ Keep Screen On while reading: ON" : @"☀️ Keep Screen On while reading: OFF")
        : (self.keepScreenOn ? @"☀️ Giữ sáng màn hình khi đọc: BẬT" : @"☀️ Giữ sáng màn hình khi đọc: TẮT");
    [sheet addAction:[UIAlertAction actionWithTitle:scrLabel style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.keepScreenOn = !self.keepScreenOn;
        [[NSUserDefaults standardUserDefaults] setBool:self.keepScreenOn forKey:@"VSToolsKeepScreenOn"];
        [UIApplication sharedApplication].idleTimerDisabled = (self.keepScreenOn && self.isPlaying && !self.isPaused);
        [self showToast:(self.keepScreenOn
            ? (en ? @"Keep Screen On enabled while TTS is playing." : @"Đã BẬT giữ sáng màn hình khi TTS đang đọc (tự tắt khi dừng hoặc hết giờ hẹn ⏱).")
            : (en ? @"Keep Screen On disabled." : @"Đã TẮT giữ sáng màn hình."))];
    }]];

    NSString *hlLabel = en
        ? (self.highlightEnabled ? @"✨ Sentence Highlight: ON" : @"✨ Sentence Highlight: OFF")
        : (self.highlightEnabled ? @"✨ Highlight câu đang đọc: BẬT" : @"✨ Highlight câu đang đọc: TẮT");
    [sheet addAction:[UIAlertAction actionWithTitle:hlLabel style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.highlightEnabled = !self.highlightEnabled;
        [[NSUserDefaults standardUserDefaults] setBool:self.highlightEnabled forKey:@"VSToolsHighlightEnabled"];
        if (!self.highlightEnabled) [self clearHighlightInReader];
    }]];

    NSString *uiLangLabel = en ? @"🌍 UI Language: English (Switch to Tiếng Việt)" : @"🌍 Ngôn ngữ giao diện: Tiếng Việt (Đổi English)";
    [sheet addAction:[UIAlertAction actionWithTitle:uiLangLabel style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self setSyncedLanguage:(en ? @"vi" : @"en")];
        [self showToast:([self isEnglishUI] ? @"Language switched to English." : @"Đã chuyển ngôn ngữ sang Tiếng Việt.")];
    }]];

    [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"🗑 Clear WebView/URL Cache" : @"🗑 Xóa Cache (Khi lỗi ảnh/mạng)") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self flushCacheAndRefreshUI:^{
            [self showToast:(en ? @"Cleared URLSession & WebView cache." : @"Đã xóa cache URLSession & WebView (giữ nguyên Cloudflare cookies).")];
        }];
    }]];

    [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"👁 Hide VS Button (3-finger tap to restore)" : @"👁 Ẩn nút VS (Chạm 3 ngón để mở lại)") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        self.floatingBtn.hidden = YES;
    }]];

    [sheet addAction:[UIAlertAction actionWithTitle:(en ? @"Close" : @"Đóng") style:UIAlertActionStyleCancel handler:nil]];

    if (sheet.popoverPresentationController && self.floatingBtn) {
        sheet.popoverPresentationController.sourceView = self.floatingBtn;
        sheet.popoverPresentationController.sourceRect = self.floatingBtn.bounds;
    }
    [presenter presentViewController:sheet animated:YES completion:nil];
}

@end

__attribute__((constructor))
static void VietSourceToolsEntry(void) {
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *note) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [[VSToolsManager shared] installIfNeeded];
        });
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIWindowDidBecomeVisibleNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *note) {
        [[VSToolsManager shared] bringToFrontIfNeeded];
    }];
}
