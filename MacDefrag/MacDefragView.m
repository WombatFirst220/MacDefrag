//
//  MacDefragView.m
//  MacDefrag
//
//  Created by Johannes Ehrlich on 06.05.26.
//
//  A nostalgia screen saver that recreates the disk-defragmentation tools of
//  several classic operating systems. The underlying cluster simulation is
//  shared; each *theme* re-skins the chrome, palette and (for MS-DOS) the
//  rendering style. Optional procedurally-synthesised hard-disk sounds are
//  generated in real time and timed to the read/write head movements.
//

#import "MacDefragView.h"
@import AVFoundation;
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <os/lock.h>

// Grid dimensions – classic 80-column DOS feel
#define GRID_COLS 80
#define GRID_ROWS 35
#define TOTAL_BLOCKS (GRID_COLS * GRID_ROWS)

typedef NS_ENUM(uint8_t, BlockState) {
    BlockStateFree      = 0,  // free space
    BlockStateUsed      = 1,  // data, not yet moved (= "fragmented")
    BlockStateSystem    = 2,  // system / kernel files
    BlockStateBad       = 3,  // bad sector
    BlockStateOptimized = 4,  // contiguous / done
    BlockStateReading   = 5,  // head reading this cluster
    BlockStateWriting   = 6,  // head writing this cluster
    BlockStateCleared   = 7,  // source cluster after move
};

typedef NS_ENUM(NSInteger, DefragPhase) {
    DefragPhaseScan     = 0,
    DefragPhaseAnalyze  = 1,
    DefragPhaseDefrag   = 2,
    DefragPhaseComplete = 3,
    DefragPhaseBoot     = 4,  // BIOS power-on screen, once before the first scan
};

// Available skins. Keep MacDefragThemeRandom last; everything below it is a
// concrete theme that can be selected directly.
typedef NS_ENUM(NSInteger, MacDefragTheme) {
    MacDefragThemeDOS     = 0,   // MS-DOS 6.x DEFRAG (text mode)
    MacDefragThemeWin9x   = 1,   // Windows 95/98 Disk Defragmenter
    MacDefragThemeMacOS   = 2,   // Classic Mac OS / Norton Speed Disk
    MacDefragThemeOS2     = 3,   // OS/2 Warp – GammaTech HPFS Optimizer
    MacDefragThemeBeOS    = 4,   // BeOS
    MacDefragThemeCount   = 5,
    MacDefragThemeRandom  = 5,   // pick a fresh concrete theme each cycle
};

// Defaults keys (stored via ScreenSaverDefaults)
static NSString *const kKeyTheme   = @"Theme";
static NSString *const kKeySound   = @"SoundEnabled";
static NSString *const kKeyVolume  = @"Volume";
static NSString *const kKeyBoot    = @"BootScreen";

// Audio "voice" types, triggered from the animation.
typedef NS_ENUM(int, MDClickType) {
    MDClickRead  = 0,  // short head tick while reading
    MDClickWrite = 1,  // short head tick while writing
    MDClickSeek  = 2,  // longer seek "chirp" when the head jumps far
    MDClickScan  = 3,  // faint tick during the scan sweep
    MDClickBeep  = 4,  // PC-speaker beep at the end of the BIOS boot screen
};

// ===========================================================================
#pragma mark - Procedural hard-disk audio
// ===========================================================================

#define MD_MAX_VOICES 32

typedef struct {
    int     active;
    int     type;
    double  t;       // seconds since the voice started
    double  phase;   // running oscillator phase (for chirps)
    double  freq;    // base frequency
    uint32_t rng;    // per-voice noise state
} MDVoice;

// A single, process-wide engine. Screen-saver hosts (System Settings, the
// preview, the full-screen runner) may create several view instances; routing
// every one through this shared object guarantees there is never more than one
// running engine — so volume can't stack and nothing keeps playing in the
// background once the animating view stops or is deallocated.
@interface MacDefragAudio : NSObject
@property (nonatomic) float volume;
+ (instancetype)shared;
- (void)startWithVolume:(float)volume;
- (void)stop;
- (void)tick:(MDClickType)type;
@end

@implementation MacDefragAudio {
    AVAudioEngine     *_engine;
    AVAudioSourceNode *_src;
    double             _sr;
    double             _humPhase;
    double             _whinePhase;
    double             _lfoPhase;
    uint32_t           _rng;
    os_unfair_lock     _lock;
    MDVoice            _voices[MD_MAX_VOICES];
    BOOL               _running;
}

+ (instancetype)shared {
    static MacDefragAudio *s_shared = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s_shared = [[MacDefragAudio alloc] init]; });
    return s_shared;
}

- (instancetype)init {
    if ((self = [super init])) {
        _lock = OS_UNFAIR_LOCK_INIT;
        _rng = 0x9e3779b9u;
        _volume = 0.5f;
        _sr = 44100.0;
    }
    return self;
}

static inline float md_noise(uint32_t *s) {
    // xorshift32 → white noise in [-1, 1]; cheap and realtime-safe.
    uint32_t x = *s;
    x ^= x << 13; x ^= x >> 17; x ^= x << 5;
    *s = x ? x : 0x1234567u;
    return (float)((double)x / 2147483648.0 - 1.0);
}

- (void)startWithVolume:(float)volume {
    self.volume = volume;
    if (_running) return;       // already playing — just update the volume above
    @try {
        _engine = [[AVAudioEngine alloc] init];
        AVAudioFormat *fmt = [_engine.outputNode outputFormatForBus:0];
        _sr = fmt.sampleRate > 0 ? fmt.sampleRate : 44100.0;
        AVAudioChannelCount channels = fmt.channelCount > 0 ? fmt.channelCount : 2;

        __weak MacDefragAudio *weakSelf = self;
        _src = [[AVAudioSourceNode alloc] initWithRenderBlock:
                ^OSStatus(BOOL *isSilence, const AudioTimeStamp *ts,
                          AVAudioFrameCount frameCount, AudioBufferList *abl) {
            MacDefragAudio *s = weakSelf;
            if (!s) { *isSilence = YES; return noErr; }
            [s renderInto:abl frames:frameCount];
            return noErr;
        }];

        AVAudioFormat *srcFmt = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:_sr
                                                                              channels:channels];
        [_engine attachNode:_src];
        // connect:to:format: is soft-deprecated in macOS 27 but is the only
        // variant available on our 26.0 deployment target.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        [_engine connect:_src to:_engine.mainMixerNode format:srcFmt];
#pragma clang diagnostic pop
        _engine.mainMixerNode.outputVolume = _volume;

        NSError *err = nil;
        if ([_engine startAndReturnError:&err]) {
            _running = YES;
        }
    } @catch (__unused NSException *e) {
        _engine = nil; _src = nil; _running = NO;
    }
}

- (void)stop {
    if (!_running) return;
    @try { [_engine stop]; } @catch (__unused NSException *e) {}
    _running = NO;
    _engine = nil;
    _src = nil;
    os_unfair_lock_lock(&_lock);
    memset(_voices, 0, sizeof(_voices));
    os_unfair_lock_unlock(&_lock);
}

- (void)setVolume:(float)volume {
    _volume = MAX(0.0f, MIN(1.0f, volume));
    if (_running) _engine.mainMixerNode.outputVolume = _volume;
}

- (void)tick:(MDClickType)type {
    if (!_running) return;
    os_unfair_lock_lock(&_lock);
    for (int i = 0; i < MD_MAX_VOICES; i++) {
        if (!_voices[i].active) {
            _voices[i].active = 1;
            _voices[i].type   = type;
            _voices[i].t      = 0.0;
            _voices[i].phase  = 0.0;
            _rng = _rng * 1664525u + 1013904223u;
            _voices[i].rng    = _rng ? _rng : 0x2545F491u;
            switch (type) {
                case MDClickRead:  _voices[i].freq = 1850.0; break;
                case MDClickWrite: _voices[i].freq = 1250.0; break;
                case MDClickScan:  _voices[i].freq = 3000.0; break;
                case MDClickSeek:  _voices[i].freq = 1700.0; break;
                case MDClickBeep:  _voices[i].freq =  900.0; break;
            }
            break;
        }
    }
    os_unfair_lock_unlock(&_lock);
}

- (void)renderInto:(AudioBufferList *)abl frames:(AVAudioFrameCount)frames {
    const double sr = _sr;
    const double twoPi = 2.0 * M_PI;

    // Snapshot a working copy of the voices under the lock; advance & write
    // back afterwards. Keeps the critical section tiny.
    MDVoice local[MD_MAX_VOICES];
    os_unfair_lock_lock(&_lock);
    memcpy(local, _voices, sizeof(local));
    os_unfair_lock_unlock(&_lock);

    // Gather channel pointers.
    float *ch[8]; UInt32 nch = abl->mNumberBuffers; if (nch > 8) nch = 8;
    for (UInt32 c = 0; c < nch; c++) ch[c] = (float *)abl->mBuffers[c].mData;

    for (AVAudioFrameCount n = 0; n < frames; n++) {
        // --- Continuous platter ambience -----------------------------------
        _humPhase   += twoPi * 78.0  / sr; if (_humPhase   > twoPi) _humPhase   -= twoPi;
        _whinePhase += twoPi * 2550.0/ sr; if (_whinePhase > twoPi) _whinePhase -= twoPi;
        _lfoPhase   += twoPi * 0.7   / sr; if (_lfoPhase   > twoPi) _lfoPhase   -= twoPi;

        double hum   = 0.055 * sin(_humPhase) + 0.018 * sin(_humPhase * 2.0);
        double whine = 0.010 * sin(_whinePhase) * (0.5 + 0.5 * sin(_lfoPhase));
        double floorNoise = 0.006 * md_noise(&_rng);
        double sample = hum + whine + floorNoise;

        // --- Active head ticks / seeks --------------------------------------
        for (int v = 0; v < MD_MAX_VOICES; v++) {
            if (!local[v].active) continue;
            double t = local[v].t;
            double dur, s = 0.0;
            if (local[v].type == MDClickBeep) {
                dur = 0.20;
                // PC speaker: a plain square wave, faded in/out over 3 ms so
                // the edges don't click.
                local[v].phase += twoPi * local[v].freq / sr;
                if (local[v].phase > twoPi) local[v].phase -= twoPi;
                double env = MIN(1.0, MIN(t, dur - t) / 0.003);
                if (env < 0) env = 0;
                s = (local[v].phase < M_PI ? 1.0 : -1.0) * env * 0.22;
            } else if (local[v].type == MDClickSeek) {
                dur = 0.075;
                // Descending chirp + grit → the "zip" of an arm sweep.
                double f = local[v].freq * (1.0 - 0.78 * (t / dur));
                local[v].phase += twoPi * f / sr;
                double env = exp(-t * 26.0) * (1.0 - t / dur);
                if (env < 0) env = 0;
                s = (0.6 * sin(local[v].phase) + 0.4 * md_noise(&local[v].rng)) * env * 0.5;
            } else {
                dur = 0.010;
                // Sharp filtered click: noise + a touch of pitched body.
                double env = exp(-t * 520.0);
                local[v].phase += twoPi * local[v].freq / sr;
                double body = 0.35 * sin(local[v].phase);
                double amp  = (local[v].type == MDClickScan) ? 0.18 : 0.42;
                s = (md_noise(&local[v].rng) * 0.65 + body) * env * amp;
            }
            sample += s;
            local[v].t += 1.0 / sr;
            if (local[v].t >= dur) local[v].active = 0;
        }

        if (sample >  1.0) sample =  1.0;
        if (sample < -1.0) sample = -1.0;
        for (UInt32 c = 0; c < nch; c++) ch[c][n] = (float)sample;
    }

    // Persist advanced voice state.
    os_unfair_lock_lock(&_lock);
    memcpy(_voices, local, sizeof(local));
    os_unfair_lock_unlock(&_lock);
}

@end

// ===========================================================================
#pragma mark - View
// ===========================================================================

static NSColor *rgb(CGFloat r, CGFloat g, CGFloat b) {
    return [NSColor colorWithRed:r green:g blue:b alpha:1.0];
}

@interface MacDefragView () {
    uint8_t _initial[TOTAL_BLOCKS];   // fragmented layout (revealed during scan)
    uint8_t _blocks[TOTAL_BLOCKS];    // live display state

    DefragPhase _phase;
    NSInteger   _phaseFrames;

    NSInteger   _scanIndex;

    NSInteger   _writeHead;
    NSInteger   _readHead;
    NSInteger   _defragSteps;
    NSInteger   _totalToMove;
    NSInteger   _animReadBlock;
    NSInteger   _animWriteBlock;
    NSInteger   _animSubFrame;
    NSInteger   _lastReadBlock;       // for seek-distance detection (audio)

    float       _progress;
    NSString   *_statusLine1;
    NSString   *_statusLine2;

    NSFont     *_font;
    NSFont     *_fontTitle;
    NSFont     *_glyphFont;           // monospaced map font (DOS)
    CGFloat     _glyphSize;

    NSTimeInterval _defragStart;
    NSInteger      _clusterCounter;
    NSInteger      _fragPercent;

    // settings
    MacDefragTheme _themeSetting;     // what the user chose (may be Random)
    MacDefragTheme _theme;            // the concrete theme in effect this cycle
    BOOL           _soundEnabled;
    float          _volume;
    BOOL           _bootEnabled;      // show the BIOS boot screen when the saver starts

    NSFont        *_bootFont;

    // configure sheet
    NSWindow       *_configWindow;
    NSPopUpButton  *_themePopup;
    NSButton       *_soundCheck;
    NSButton       *_bootCheck;
    NSSlider       *_volumeSlider;
}
@end

@implementation MacDefragView

- (instancetype)initWithFrame:(NSRect)frame isPreview:(BOOL)isPreview {
    self = [super initWithFrame:frame isPreview:isPreview];
    if (self) {
        [self setAnimationTimeInterval:1.0 / 30.0];
        [self loadSettings];
        [self buildInitialLayout];
        [self resetToScanPhase];
    }
    return self;
}

// ---------------------------------------------------------------------------
#pragma mark - Settings
// ---------------------------------------------------------------------------

- (ScreenSaverDefaults *)defaults {
    NSString *ident = [[NSBundle bundleForClass:[self class]] bundleIdentifier]
                      ?: @"de.johannesehrlich.MacDefrag";
    ScreenSaverDefaults *d = [ScreenSaverDefaults defaultsForModuleWithName:ident];
    [d registerDefaults:@{ kKeyTheme:  @(MacDefragThemeDOS),
                           kKeySound:  @NO,
                           kKeyVolume: @0.5f,
                           kKeyBoot:   @YES }];
    return d;
}

- (void)loadSettings {
    ScreenSaverDefaults *d = [self defaults];
    NSInteger t = [d integerForKey:kKeyTheme];
    if (t < 0 || t > MacDefragThemeRandom) t = MacDefragThemeDOS;
    _themeSetting = (MacDefragTheme)t;
    _soundEnabled = [d boolForKey:kKeySound];
    _volume       = [d floatForKey:kKeyVolume];
    _bootEnabled  = [d boolForKey:kKeyBoot];
    [self resolveTheme];
}

- (void)resolveTheme {
    if (_themeSetting == MacDefragThemeRandom) {
        _theme = (MacDefragTheme)arc4random_uniform((uint32_t)MacDefragThemeCount);
    } else {
        _theme = _themeSetting;
    }
    _font = nil; _fontTitle = nil; _glyphFont = nil;  // force font rebuild
}

// ---------------------------------------------------------------------------
#pragma mark - Layout / simulation setup
// ---------------------------------------------------------------------------

- (void)buildInitialLayout {
    for (NSInteger i = 0; i < TOTAL_BLOCKS; i++) {
        float pos = (float)i / TOTAL_BLOCKS;
        if (pos < 0.07) {
            _initial[i] = (arc4random_uniform(8) < 7) ? BlockStateSystem : BlockStateFree;
        } else if (pos < 0.72) {
            double wave = sin(i * 0.31) * sin(i * 0.13) + sin(i * 0.07);
            _initial[i] = (wave > -0.25) ? BlockStateUsed : BlockStateFree;
        } else {
            _initial[i] = (arc4random_uniform(7) < 2) ? BlockStateUsed : BlockStateFree;
        }
    }
    for (NSInteger i = 0; i < TOTAL_BLOCKS / 65; i++) {
        _initial[arc4random_uniform(TOTAL_BLOCKS)] = BlockStateBad;
    }

    BOOL seenFree = NO;
    _totalToMove  = 0;
    for (NSInteger i = 0; i < TOTAL_BLOCKS; i++) {
        uint8_t b = _initial[i];
        if (b == BlockStateFree)  { seenFree = YES; continue; }
        if (seenFree && b != BlockStateBad) _totalToMove++;
    }
    if (_totalToMove < 1) _totalToMove = 1;

    _fragPercent    = MIN(94, MAX(28, (NSInteger)(_totalToMove * 280 / TOTAL_BLOCKS)));
    _clusterCounter = 100000 + arc4random_uniform(500000);
}

- (void)resetToScanPhase {
    memset(_blocks, BlockStateFree, sizeof(_blocks));
    _phase         = DefragPhaseScan;
    _phaseFrames   = 0;
    _scanIndex     = 0;
    _writeHead     = 0;
    _readHead      = 0;
    _defragSteps   = 0;
    _animReadBlock = -1;
    _animWriteBlock= -1;
    _animSubFrame  = -1;
    _lastReadBlock = 0;
    _progress      = 0.0f;
    _statusLine1   = @"Scanning Macintosh HD...";
    _statusLine2   = @"Reading volume metadata...";
}

// ---------------------------------------------------------------------------
#pragma mark - ScreenSaverView lifecycle
// ---------------------------------------------------------------------------

- (void)startAnimation {
    [super startAnimation];
    [self loadSettings];
    [self buildInitialLayout];
    [self resetToScanPhase];
    [self startAudioIfNeeded];
    // Only here — once per activation, not when a cycle restarts.
    if ([self wantsBootScreen]) [self beginBootScreen];
}

- (void)stopAnimation {
    [super stopAnimation];
    [[MacDefragAudio shared] stop];
}

- (void)dealloc {
    // Guarantee the shared engine is silenced if this view goes away without a
    // matching stopAnimation (which is how the host can otherwise "leak" sound).
    [[MacDefragAudio shared] stop];
}

- (void)startAudioIfNeeded {
    // Sound only ever plays for the real full-screen saver — never the tiny
    // System-Settings preview, and never merely because the options sheet was
    // opened. The shared singleton ensures a single engine at any time.
    if (self.isPreview || !_soundEnabled) {
        [[MacDefragAudio shared] stop];
        return;
    }
    [[MacDefragAudio shared] startWithVolume:_volume];
}

- (BOOL)isOpaque { return YES; }

// ---------------------------------------------------------------------------
#pragma mark - Per-frame animation
// ---------------------------------------------------------------------------

- (void)animateOneFrame {
    _phaseFrames++;
    switch (_phase) {
        case DefragPhaseScan:     [self tickScan];     break;
        case DefragPhaseAnalyze:  [self tickAnalyze];  break;
        case DefragPhaseDefrag:   [self tickDefrag];   break;
        case DefragPhaseComplete: [self tickComplete]; break;
        case DefragPhaseBoot:     [self tickBoot];     break;
    }
    [self setNeedsDisplay:YES];
}

- (void)tickScan {
    NSInteger batch = MAX(1, TOTAL_BLOCKS / 60);
    NSInteger before = _scanIndex;
    for (NSInteger i = 0; i < batch && _scanIndex < TOTAL_BLOCKS; i++, _scanIndex++) {
        _blocks[_scanIndex] = _initial[_scanIndex];
    }
    if ((before / 40) != (_scanIndex / 40)) [[MacDefragAudio shared] tick:MDClickScan];

    static NSString *const msgs[] = {
        @"Reading volume superblock...",
        @"Scanning volume structure...",
        @"Reading file catalog...",
        @"Scanning /System...",
        @"Scanning /Applications...",
        @"Scanning /Users...",
        @"Scanning /Library...",
        @"Building extent map..."
    };
    NSInteger step = (NSInteger)(_scanIndex * 8.0 / TOTAL_BLOCKS);
    _statusLine1 = msgs[MIN(step, 7)];
    _statusLine2 = [NSString stringWithFormat:@"Cluster %ld of %d", (long)_scanIndex, TOTAL_BLOCKS];

    if (_scanIndex >= TOTAL_BLOCKS) {
        _phase       = DefragPhaseAnalyze;
        _phaseFrames = 0;
        _statusLine1 = [NSString stringWithFormat:
                        @"Analysis complete — disk is %ld%% fragmented.", (long)_fragPercent];
        _statusLine2 = @"Defragmentation recommended.";
    }
}

- (void)tickAnalyze {
    if (_phaseFrames % 20 < 10) {
        _statusLine1 = [NSString stringWithFormat:
                        @"Disk: %ld%% fragmented  —  Optimization required.", (long)_fragPercent];
    } else {
        NSInteger nUsed = [self countState:BlockStateUsed] + [self countState:BlockStateSystem];
        NSInteger nFree = [self countState:BlockStateFree];
        NSInteger nBad  = [self countState:BlockStateBad];
        _statusLine1 = [NSString stringWithFormat:
                        @"Clusters — Used: %ld   Free: %ld   Bad: %ld   Total: %d",
                        (long)nUsed, (long)nFree, (long)nBad, TOTAL_BLOCKS];
    }

    if (_phaseFrames >= 60) {
        _phase          = DefragPhaseDefrag;
        _phaseFrames    = 0;
        _defragStart    = [NSDate timeIntervalSinceReferenceDate];
        _animSubFrame   = -1;
        _writeHead      = 0;
        _readHead       = 0;
        _defragSteps    = 0;
        _statusLine1    = @"Defragmenting disk...";
        _statusLine2    = @"";
    }
}

- (void)tickDefrag {
    _animSubFrame++;
    NSInteger sub = _animSubFrame % 3;

    if (sub == 0) {
        if (_animWriteBlock >= 0) _blocks[_animWriteBlock] = BlockStateOptimized;
        if (_animReadBlock  >= 0) _blocks[_animReadBlock]  = BlockStateFree;
        _defragSteps++;
        _progress = MIN(1.0f, (float)_defragSteps / _totalToMove);

        [self findNextBlocksToMove];
        if (_animReadBlock < 0) { [self finalizeDefrag]; return; }

        _blocks[_animReadBlock] = BlockStateReading;
        _clusterCounter += arc4random_uniform(12) + 3;
        _statusLine2 = [NSString stringWithFormat:@"Reading cluster:  %07ld", (long)_clusterCounter];

        // Audio: a tick per read, plus a seek "chirp" when the head jumps far.
        [[MacDefragAudio shared] tick:MDClickRead];
        if (labs(_animReadBlock - _lastReadBlock) > GRID_COLS) [[MacDefragAudio shared] tick:MDClickSeek];
        _lastReadBlock = _animReadBlock;

    } else if (sub == 1) {
        if (_animReadBlock >= 0) _blocks[_animReadBlock] = BlockStateCleared;
        if (_animWriteBlock>= 0) _blocks[_animWriteBlock]= BlockStateWriting;
        _clusterCounter += arc4random_uniform(12) + 3;
        _statusLine2 = [NSString stringWithFormat:@"Writing cluster:  %07ld", (long)_clusterCounter];
        [[MacDefragAudio shared] tick:MDClickWrite];
    }

    NSTimeInterval el  = [NSDate timeIntervalSinceReferenceDate] - _defragStart;
    NSInteger totalSec = (NSInteger)el;
    _statusLine1 = [NSString stringWithFormat:
                    @"Defragmenting disk...   %02ld:%02ld:%02ld elapsed   %3.0f%% complete",
                    (long)(totalSec / 3600), (long)((totalSec % 3600) / 60),
                    (long)(totalSec % 60), _progress * 100.0];
}

- (void)findNextBlocksToMove {
    while (_writeHead < TOTAL_BLOCKS) {
        uint8_t b = _blocks[_writeHead];
        if (b == BlockStateFree || b == BlockStateCleared) break;
        _writeHead++;
    }
    _readHead = _writeHead + 1;
    while (_readHead < TOTAL_BLOCKS) {
        uint8_t b = _blocks[_readHead];
        if (b == BlockStateUsed || b == BlockStateSystem) break;
        _readHead++;
    }
    if (_writeHead >= TOTAL_BLOCKS || _readHead >= TOTAL_BLOCKS) {
        _animReadBlock  = -1;
        _animWriteBlock = -1;
    } else {
        _animReadBlock  = _readHead;
        _animWriteBlock = _writeHead;
    }
}

- (void)finalizeDefrag {
    for (NSInteger i = 0; i < TOTAL_BLOCKS; i++) {
        uint8_t b = _blocks[i];
        if (b == BlockStateUsed || b == BlockStateSystem || b == BlockStateCleared) {
            _blocks[i] = BlockStateOptimized;
        }
    }
    _progress    = 1.0f;
    _phase       = DefragPhaseComplete;
    _phaseFrames = 0;
    _statusLine1 = @"Defragmentation complete.  The disk is now fully optimized.";
    _statusLine2 = @"";
}

- (void)tickComplete {
    if (_phaseFrames >= 120) {
        [self resolveTheme];          // re-roll the theme if "Random" is active
        [self buildInitialLayout];
        [self resetToScanPhase];
    }
}

// ---------------------------------------------------------------------------
#pragma mark - Drawing entry point
// ---------------------------------------------------------------------------

- (void)drawRect:(NSRect)rect {
    [self refreshFonts];
    [rgb(0,0,0) setFill];
    NSRectFill(self.bounds);

    if (_phase == DefragPhaseBoot) { [self drawBootScreen]; return; }

    switch (_theme) {
        case MacDefragThemeDOS:   [self drawDOS];   break;
        case MacDefragThemeWin9x: [self drawWin9x]; break;
        case MacDefragThemeMacOS: [self drawMacOS]; break;
        case MacDefragThemeOS2:   [self drawOS2];   break;
        case MacDefragThemeBeOS:  [self drawBeOS];  break;
        default:                  [self drawDOS];   break;
    }
}

- (void)refreshFonts {
    CGFloat fs = self.isPreview ? 7.0 : MAX(11.0, self.bounds.size.height / 75.0);
    if (_font && fabs(_font.pointSize - fs) < 0.5) return;

    NSString *mono = (_theme == MacDefragThemeDOS) ? @"Menlo" : @"Menlo";
    _font = [NSFont fontWithName:mono size:fs]
            ?: [NSFont monospacedSystemFontOfSize:fs weight:NSFontWeightRegular];

    if (_theme == MacDefragThemeDOS) {
        _fontTitle = [NSFont fontWithName:@"Menlo-Bold" size:fs]
                     ?: [NSFont monospacedSystemFontOfSize:fs weight:NSFontWeightBold];
    } else {
        _fontTitle = [NSFont boldSystemFontOfSize:fs * 1.05];
        _font      = [NSFont systemFontOfSize:fs];
    }
    _glyphFont = nil;   // recomputed against the map rect each draw
}

// ===========================================================================
#pragma mark - Theme palettes
// ===========================================================================

- (NSColor *)colorForState:(BlockState)state {
    switch (_theme) {
        case MacDefragThemeWin9x:
            switch (state) {
                case BlockStateFree:      return rgb(1.00, 1.00, 1.00);
                case BlockStateUsed:      return rgb(0.80, 0.12, 0.12); // fragmented = red
                case BlockStateSystem:    return rgb(0.00, 0.50, 0.00); // green = unmovable
                case BlockStateBad:       return rgb(0.10, 0.10, 0.10);
                case BlockStateOptimized: return rgb(0.10, 0.22, 0.80); // contiguous = blue
                case BlockStateReading:   return rgb(0.20, 0.85, 0.20);
                case BlockStateWriting:   return rgb(1.00, 0.60, 0.00);
                case BlockStateCleared:   return rgb(0.62, 0.70, 0.95);
            } break;
        case MacDefragThemeMacOS:
            switch (state) {
                case BlockStateFree:      return rgb(0.96, 0.96, 0.97);
                case BlockStateUsed:      return rgb(0.22, 0.36, 0.76);
                case BlockStateSystem:    return rgb(0.52, 0.24, 0.62);
                case BlockStateBad:       return rgb(0.80, 0.12, 0.12);
                case BlockStateOptimized: return rgb(0.20, 0.66, 0.32);
                case BlockStateReading:   return rgb(0.96, 0.56, 0.12);
                case BlockStateWriting:   return rgb(0.92, 0.22, 0.22);
                case BlockStateCleared:   return rgb(0.74, 0.82, 0.96);
            } break;
        case MacDefragThemeOS2:
            switch (state) {
                case BlockStateFree:      return rgb(0.92, 0.92, 0.92);
                case BlockStateUsed:      return rgb(0.30, 0.46, 0.86);
                case BlockStateSystem:    return rgb(0.10, 0.28, 0.55);
                case BlockStateBad:       return rgb(0.72, 0.04, 0.04);
                case BlockStateOptimized: return rgb(0.10, 0.60, 0.74);
                case BlockStateReading:   return rgb(1.00, 0.34, 0.18);
                case BlockStateWriting:   return rgb(1.00, 0.80, 0.10);
                case BlockStateCleared:   return rgb(0.72, 0.80, 0.95);
            } break;
        case MacDefragThemeBeOS:
            switch (state) {
                case BlockStateFree:      return rgb(0.93, 0.93, 0.92);
                case BlockStateUsed:      return rgb(0.26, 0.50, 0.55);
                case BlockStateSystem:    return rgb(0.15, 0.30, 0.40);
                case BlockStateBad:       return rgb(0.70, 0.12, 0.12);
                case BlockStateOptimized: return rgb(0.20, 0.62, 0.60);
                case BlockStateReading:   return rgb(0.98, 0.78, 0.12); // BeOS yellow
                case BlockStateWriting:   return rgb(0.96, 0.46, 0.10);
                case BlockStateCleared:   return rgb(0.72, 0.82, 0.80);
            } break;
        case MacDefragThemeDOS:
        default:
            switch (state) {
                case BlockStateFree:      return rgb(0.00, 0.00, 0.53);
                case BlockStateUsed:      return rgb(0.83, 0.83, 0.83);
                case BlockStateSystem:    return rgb(0.20, 0.85, 0.85);
                case BlockStateBad:       return rgb(0.80, 0.12, 0.12);
                case BlockStateOptimized: return rgb(0.40, 1.00, 1.00);
                case BlockStateReading:   return rgb(1.00, 0.28, 0.28);
                case BlockStateWriting:   return rgb(1.00, 1.00, 0.30);
                case BlockStateCleared:   return rgb(0.00, 0.22, 0.55);
            } break;
    }
    return rgb(0, 0, 0);
}

// ===========================================================================
#pragma mark - Shared block-grid (square) renderer  – used by all GUI themes
// ===========================================================================

- (void)drawSquareGridInRect:(NSRect)mapRect bevel:(BOOL)bevel {
    CGFloat blockW = mapRect.size.width  / GRID_COLS;
    CGFloat blockH = mapRect.size.height / GRID_ROWS;
    CGFloat pad = MAX(0.3, MIN(1.4, blockW * 0.08));

    for (NSInteger row = 0; row < GRID_ROWS; row++) {
        for (NSInteger col = 0; col < GRID_COLS; col++) {
            NSInteger idx = row * GRID_COLS + col;
            BlockState st = (BlockState)_blocks[idx];
            CGFloat x = mapRect.origin.x + col * blockW;
            CGFloat y = mapRect.origin.y + mapRect.size.height - (row + 1) * blockH;
            NSRect r = NSMakeRect(x + pad, y + pad, blockW - pad * 2, blockH - pad * 2);
            [[self colorForState:st] setFill];
            NSRectFill(r);
        }
    }
    if (bevel) {
        [[NSColor colorWithWhite:0.4 alpha:1.0] setStroke];
        [[NSBezierPath bezierPathWithRect:mapRect] stroke];
    }
}

// ===========================================================================
#pragma mark - MS-DOS theme  (authentic text mode)
// ===========================================================================
//
// The whole screen is rendered as if it were an 80×N text console: the cluster
// map is drawn with █ · r W B X characters and everything is framed with
// double-line box-drawing borders, the way MS-DOS 6.x DEFRAG looked.

#define DOS_BG      rgb(0.00, 0.00, 0.62)
#define DOS_FRAME   rgb(0.20, 0.85, 0.85)   // cyan double lines
#define DOS_YELLOW  rgb(1.00, 1.00, 0.33)
#define DOS_WHITE   rgb(1.00, 1.00, 1.00)
#define DOS_CYAN    rgb(0.40, 1.00, 1.00)
#define DOS_GRAY    rgb(0.78, 0.78, 0.78)

- (void)dosGlyphForState:(BlockState)st out:(unichar *)c color:(NSColor **)col {
    switch (st) {
        case BlockStateFree:      *c = 0x00B7; *col = rgb(0.20,0.20,0.62); break; // ·
        case BlockStateCleared:   *c = 0x00B7; *col = rgb(0.35,0.35,0.75); break; // ·
        case BlockStateUsed:      *c = 0x2588; *col = DOS_GRAY;            break; // █
        case BlockStateSystem:    *c = 0x2593; *col = DOS_CYAN;           break; // ▓
        case BlockStateOptimized: *c = 0x2588; *col = rgb(0.40,1.00,1.00);break; // █
        case BlockStateReading:   *c = 'r';    *col = rgb(1.00,0.30,0.30);break;
        case BlockStateWriting:   *c = 'W';    *col = rgb(1.00,1.00,0.30);break;
        case BlockStateBad:       *c = 'B';    *col = rgb(1.00,0.45,0.45);break;
        default:                  *c = 0x2588; *col = DOS_GRAY;           break;
    }
}

- (void)drawDOS {
    [DOS_BG setFill];
    NSRectFill(self.bounds);

    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat fs = _font.pointSize;
    CGFloat menuH   = fs * 2.0;
    CGFloat statusH = self.isPreview ? 54.0 : MAX(96.0, H * 0.22);
    CGFloat pad     = self.isPreview ? 6.0 : 14.0;

    // --- Menu bar -----------------------------------------------------------
    NSDictionary *menuA  = @{ NSFontAttributeName: _font, NSForegroundColorAttributeName: DOS_WHITE };
    NSDictionary *hotA   = @{ NSFontAttributeName: _fontTitle, NSForegroundColorAttributeName: DOS_YELLOW };
    CGFloat my = H - menuH * 0.72;
    CGFloat mx = pad;
    NSArray *menu = @[@"Optimize", @"Method", @"Drive", @"Configure"];
    for (NSString *item in menu) {
        NSString *first = [item substringToIndex:1];
        NSString *rest  = [item substringFromIndex:1];
        [first drawAtPoint:NSMakePoint(mx, my) withAttributes:hotA];
        CGFloat fw = [first sizeWithAttributes:hotA].width;
        [rest drawAtPoint:NSMakePoint(mx + fw, my) withAttributes:menuA];
        mx += [item sizeWithAttributes:menuA].width + fs * 2.0;
    }
    NSString *help = @"F1=Help";
    [help drawAtPoint:NSMakePoint(W - pad - [help sizeWithAttributes:menuA].width, my)
       withAttributes:menuA];
    [self strokeLineFrom:NSMakePoint(0, H - menuH) to:NSMakePoint(W, H - menuH)
                   color:DOS_FRAME width:1.5];

    // --- Bottom info bar (drive line + key hints), classic DEFRAG ------------
    CGFloat botH = self.isPreview ? 0.0 : fs * 1.9;
    if (botH > 0) {
        [self strokeLineFrom:NSMakePoint(0, botH) to:NSMakePoint(W, botH) color:DOS_FRAME width:1.5];
        CGFloat by = botH/2.0 - fs*0.55;
        [@"Drive C:   720.3 MB" drawAtPoint:NSMakePoint(pad, by) withAttributes:menuA];
        NSString *keys = @"F1=Help   F3=Exit   Tab=Next   Enter=Select";
        [keys drawAtPoint:NSMakePoint(W - pad - [keys sizeWithAttributes:menuA].width, by)
           withAttributes:menuA];
    }

    // The tiny preview has no room for the right-hand column — give the full
    // width to the map and a single Status box.
    if (self.isPreview) {
        NSRect mapBox = NSMakeRect(pad, statusH + pad, W - pad * 2, H - menuH - statusH - pad * 2);
        [self drawDOSBox:mapBox title:@"  Cluster Map  "];
        NSRect statusBox = NSMakeRect(pad, pad, W - pad * 2, statusH - pad);
        [self drawDOSBox:statusBox title:@"  Status  "];
        [self drawDOSGlyphMapInRect:NSInsetRect(mapBox, fs * 0.6, fs * 0.5)];
        [self drawDOSStatusInRect:NSInsetRect(statusBox, fs * 0.6, fs * 0.4)];
        return;
    }

    // --- Authentic DEFRAG layout: big map on the left, a Status box and a
    //     Legend box stacked on the right -----------------------------------
    CGFloat top    = H - menuH - pad;
    CGFloat bottom = botH + pad;
    CGFloat colH   = top - bottom;
    CGFloat mapW   = (W - pad * 3) * 0.70;
    CGFloat rightX = pad * 2 + mapW;
    CGFloat rightW = W - rightX - pad;

    NSRect mapBox    = NSMakeRect(pad, bottom, mapW, colH);
    CGFloat statH    = colH * 0.56;
    NSRect statusBox = NSMakeRect(rightX, bottom + colH - statH, rightW, statH);
    NSRect legendBox = NSMakeRect(rightX, bottom, rightW, colH - statH - pad);

    [self drawDOSBox:mapBox    title:@"  Drive C:  Cluster Map  "];
    [self drawDOSBox:statusBox title:@"  Status  "];
    [self drawDOSBox:legendBox title:@"  Legend  "];

    [self drawDOSGlyphMapInRect:NSInsetRect(mapBox, fs * 0.6, fs * 0.5)];
    [self drawDOSStatusInRect:NSInsetRect(statusBox, fs * 0.7, fs * 0.5)];
    [self drawDOSLegendInRect:NSInsetRect(legendBox, fs * 0.7, fs * 0.5)];
}

- (void)drawDOSBox:(NSRect)box title:(NSString *)title {
    // Emulated double-line border: two concentric cyan strokes.
    [DOS_FRAME setStroke];
    NSBezierPath *outer = [NSBezierPath bezierPathWithRect:box];
    [outer setLineWidth:1.2]; [outer stroke];
    NSBezierPath *inner = [NSBezierPath bezierPathWithRect:NSInsetRect(box, 2.5, 2.5)];
    [inner setLineWidth:1.0]; [inner stroke];

    if (title.length) {
        NSDictionary *a = @{ NSFontAttributeName: _fontTitle,
                             NSForegroundColorAttributeName: DOS_YELLOW };
        NSSize ts = [title sizeWithAttributes:a];
        CGFloat tx = box.origin.x + 14;
        CGFloat ty = box.origin.y + box.size.height - ts.height / 2.0 - 1.0;
        [DOS_BG setFill];
        NSRectFill(NSMakeRect(tx - 2, ty, ts.width + 4, ts.height));
        [title drawAtPoint:NSMakePoint(tx, ty) withAttributes:a];
    }
}

- (void)drawDOSGlyphMapInRect:(NSRect)r {
    // Size a monospaced font so 80 columns × 35 rows fill the box.
    CGFloat byW = r.size.width  / (GRID_COLS * 0.62);
    CGFloat byH = r.size.height / (GRID_ROWS * 1.02);
    CGFloat gs  = MAX(3.0, MIN(byW, byH));
    if (!_glyphFont || fabs(_glyphSize - gs) > 0.4) {
        _glyphFont = [NSFont fontWithName:@"Menlo" size:gs]
                     ?: [NSFont monospacedSystemFontOfSize:gs weight:NSFontWeightRegular];
        _glyphSize = gs;
    }

    NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
    ps.lineSpacing = 0; ps.maximumLineHeight = gs * 1.02; ps.minimumLineHeight = gs * 1.02;

    NSMutableAttributedString *grid = [NSMutableAttributedString new];
    unichar buf[GRID_COLS + 1];
    for (NSInteger row = 0; row < GRID_ROWS; row++) {
        // Run-length group consecutive cells that share the same block state.
        // Glyph and colour are a pure function of the state, so equal states
        // render identically — group by state, never by NSColor identity.
        NSInteger col = 0;
        while (col < GRID_COLS) {
            uint8_t st = _blocks[row*GRID_COLS+col];
            unichar gc; NSColor *gcol;
            [self dosGlyphForState:(BlockState)st out:&gc color:&gcol];
            NSInteger runLen = 0;
            while (col + runLen < GRID_COLS && _blocks[row*GRID_COLS+col+runLen] == st) {
                buf[runLen] = gc; runLen++;
            }
            NSString *s = [NSString stringWithCharacters:buf length:runLen];
            [grid appendAttributedString:[[NSAttributedString alloc] initWithString:s attributes:@{
                NSFontAttributeName: _glyphFont,
                NSForegroundColorAttributeName: gcol,
                NSParagraphStyleAttributeName: ps }]];
            col += runLen;
        }
        if (row < GRID_ROWS - 1) {
            [grid appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{
                NSFontAttributeName: _glyphFont, NSParagraphStyleAttributeName: ps }]];
        }
    }
    [grid drawInRect:r];
}

- (void)drawDOSStatusInRect:(NSRect)r {
    CGFloat fs = _font.pointSize, lineH = fs * 1.7;
    CGFloat x = r.origin.x, y = r.origin.y + r.size.height - lineH;
    NSDictionary *cyanA  = @{ NSFontAttributeName: _font, NSForegroundColorAttributeName: DOS_CYAN  };
    NSDictionary *whiteA = @{ NSFontAttributeName: _font, NSForegroundColorAttributeName: DOS_WHITE };
    NSDictionary *yellA  = @{ NSFontAttributeName: _font, NSForegroundColorAttributeName: DOS_YELLOW };

    NSString *phase;
    switch (_phase) {
        case DefragPhaseScan:     phase = @"Reading disk...";  break;
        case DefragPhaseAnalyze:  phase = @"Analyzing...";     break;
        case DefragPhaseDefrag:   phase = (_animSubFrame % 3 == 1) ? @"Writing..." : @"Reading..."; break;
        default:                  phase = @"Complete.";        break;
    }
    NSTimeInterval el = (_phase == DefragPhaseDefrag)
        ? [NSDate timeIntervalSinceReferenceDate] - _defragStart : 0;
    NSInteger sec = (NSInteger)el;

    // Leave a clear gap below the box's "Status" title, then a standalone phase
    // line followed by labelled fields. (No "Status" label here — that would
    // duplicate the box title and overlap it.)
    y -= lineH * 0.35;
    [phase drawAtPoint:NSMakePoint(x, y) withAttributes:yellA];
    y -= lineH * 1.25;

    CGFloat vx = x + fs * 5.4;
    NSString *labels[4]  = { @"Cluster", @"Complete", @"Elapsed", @"Total" };
    NSString *values[4]  = { [NSString stringWithFormat:@"%07ld", (long)_clusterCounter],
                             [NSString stringWithFormat:@"%.0f%%", _progress * 100.0],
                             [NSString stringWithFormat:@"%02ld:%02ld:%02ld",
                              (long)(sec/3600), (long)((sec%3600)/60), (long)(sec%60)],
                             [NSString stringWithFormat:@"%d", TOTAL_BLOCKS] };
    NSDictionary *vAttr[4] = { whiteA, yellA, whiteA, whiteA };
    for (int i = 0; i < 4; i++) {
        [labels[i] drawAtPoint:NSMakePoint(x, y) withAttributes:cyanA];
        [values[i] drawAtPoint:NSMakePoint(vx, y) withAttributes:vAttr[i]];
        y -= lineH;
    }
    y -= lineH * 0.3;

    // Progress bar across the box width.
    CGFloat barW = r.size.width, barH = MAX(12.0, fs * 1.1);
    if (y < r.origin.y) y = r.origin.y;
    [rgb(0.05,0.05,0.40) setFill]; NSRectFill(NSMakeRect(x, y, barW, barH));
    if (_progress > 0) { [rgb(0.20,0.90,0.20) setFill]; NSRectFill(NSMakeRect(x, y, barW*_progress, barH)); }
    [DOS_GRAY setStroke]; [[NSBezierPath bezierPathWithRect:NSMakeRect(x, y, barW, barH)] stroke];
}

- (void)drawDOSLegendInRect:(NSRect)r {
    CGFloat fs = _font.pointSize, lineH = fs * 1.55;
    CGFloat y = r.origin.y + r.size.height - lineH;
    struct { NSString *label; BlockState st; } items[] = {
        { @" Optimized",  BlockStateOptimized },
        { @" Used",       BlockStateUsed      },
        { @" System",     BlockStateSystem    },
        { @" Reading",    BlockStateReading   },
        { @" Writing",    BlockStateWriting   },
        { @" Bad / free", BlockStateBad       },
    };
    for (NSUInteger i = 0; i < sizeof(items)/sizeof(items[0]); i++) {
        if (y < r.origin.y) break;
        unichar gc; NSColor *gcol;
        [self dosGlyphForState:items[i].st out:&gc color:&gcol];
        NSString *glyph = [NSString stringWithCharacters:&gc length:1];
        [glyph drawAtPoint:NSMakePoint(r.origin.x, y)
            withAttributes:@{ NSFontAttributeName:_font, NSForegroundColorAttributeName:gcol }];
        [items[i].label drawAtPoint:NSMakePoint(r.origin.x + fs*1.2, y)
                     withAttributes:@{ NSFontAttributeName:_font, NSForegroundColorAttributeName:DOS_GRAY }];
        y -= lineH;
    }
}

// ===========================================================================
#pragma mark - Generic GUI status strip (Win9x / Mac / OS2 / BeOS)
// ===========================================================================

- (void)drawGUIStatusInRect:(NSRect)r
                       text:(NSColor *)textCol
                     accent:(NSColor *)accentCol
                     trough:(NSColor *)troughCol
                        bar:(NSColor *)barCol
                  segmented:(BOOL)segmented {
    CGFloat fs = _font.pointSize, lineH = fs * 1.7;
    CGFloat x = r.origin.x, y = r.origin.y + r.size.height - lineH;
    NSDictionary *tA = @{ NSFontAttributeName:_font, NSForegroundColorAttributeName:textCol };
    NSDictionary *aA = @{ NSFontAttributeName:_fontTitle, NSForegroundColorAttributeName:accentCol };

    [_statusLine1 drawAtPoint:NSMakePoint(x, y) withAttributes:aA]; y -= lineH;
    [_statusLine2 drawAtPoint:NSMakePoint(x, y) withAttributes:tA]; y -= lineH * 1.2;

    // Progress bar
    CGFloat barW = r.size.width * 0.55, barH = MAX(14.0, fs * 1.2);
    NSRect bar = NSMakeRect(x, y, barW, barH);
    [troughCol setFill]; NSRectFill(bar);
    if (_progress > 0) {
        if (segmented) {
            CGFloat seg = barH * 0.55, gap = MAX(1.0, seg * 0.18);
            CGFloat fillW = barW * _progress, cx = x;
            [barCol setFill];
            while (cx + seg <= x + fillW) {
                NSRectFill(NSMakeRect(cx + 1, y + 1, seg, barH - 2));
                cx += seg + gap;
            }
        } else {
            [barCol setFill]; NSRectFill(NSMakeRect(x, y, barW * _progress, barH));
        }
    }
    [[textCol colorWithAlphaComponent:0.6] setStroke];
    [[NSBezierPath bezierPathWithRect:bar] stroke];
    [[NSString stringWithFormat:@"%3.0f%%", _progress*100.0]
        drawAtPoint:NSMakePoint(x + barW + 8, y + (barH - fs)/2.0 - 1) withAttributes:aA];

    // Compact inline legend on the right (skipped in the tiny preview, where
    // there isn't room for it without overlapping the status text).
    if (!self.isPreview) {
        [self drawGUILegendInRect:NSMakeRect(r.origin.x + r.size.width*0.62, r.origin.y,
                                             r.size.width*0.38, r.size.height)
                             text:textCol accent:accentCol];
    }
}

- (void)drawGUILegendInRect:(NSRect)r text:(NSColor *)textCol accent:(NSColor *)accentCol {
    CGFloat fs = _font.pointSize, lineH = fs * 1.5, box = fs * 0.95;
    CGFloat y = r.origin.y + r.size.height - lineH;
    [@"Legend" drawAtPoint:NSMakePoint(r.origin.x, y)
            withAttributes:@{ NSFontAttributeName:_fontTitle, NSForegroundColorAttributeName:accentCol }];
    y -= lineH;
    struct { NSString *label; BlockState st; } items[] = {
        { @"Optimized", BlockStateOptimized },
        { @"Fragmented", BlockStateUsed     },
        { @"System",    BlockStateSystem    },
        { @"Reading",   BlockStateReading   },
        { @"Writing",   BlockStateWriting   },
        { @"Bad",       BlockStateBad       },
    };
    for (NSUInteger i = 0; i < sizeof(items)/sizeof(items[0]); i++) {
        if (y < r.origin.y) break;
        [[self colorForState:items[i].st] setFill];
        NSRectFill(NSMakeRect(r.origin.x, y + 1, box, box));
        [[textCol colorWithAlphaComponent:0.5] setStroke];
        [[NSBezierPath bezierPathWithRect:NSMakeRect(r.origin.x, y + 1, box, box)] stroke];
        [items[i].label drawAtPoint:NSMakePoint(r.origin.x + box + 6, y)
                     withAttributes:@{ NSFontAttributeName:_font, NSForegroundColorAttributeName:textCol }];
        y -= lineH;
    }
}

// --- Beveled rectangle helpers (Windows / OS2 chrome) -----------------------

- (void)fillRect:(NSRect)r color:(NSColor *)c { [c setFill]; NSRectFill(r); }

- (void)bevelRect:(NSRect)r raised:(BOOL)raised width:(CGFloat)w {
    NSColor *lite = raised ? [NSColor colorWithWhite:1.0 alpha:0.9]
                           : [NSColor colorWithWhite:0.35 alpha:0.9];
    NSColor *dark = raised ? [NSColor colorWithWhite:0.35 alpha:0.9]
                           : [NSColor colorWithWhite:1.0 alpha:0.9];
    [lite setFill];
    NSRectFill(NSMakeRect(r.origin.x, r.origin.y, r.size.width, w));                       // bottom
    NSRectFill(NSMakeRect(r.origin.x, r.origin.y, w, r.size.height));                      // left
    [dark setFill];
    NSRectFill(NSMakeRect(r.origin.x, NSMaxY(r)-w, r.size.width, w));                       // top
    NSRectFill(NSMakeRect(NSMaxX(r)-w, r.origin.y, w, r.size.height));                      // right
}

// In AppKit (flipped=NO) y grows upward, so "raised" puts light on top/left.
- (void)win3dRect:(NSRect)r raised:(BOOL)raised {
    NSColor *tl = raised ? [NSColor colorWithWhite:1.0 alpha:1.0] : [NSColor colorWithWhite:0.30 alpha:1.0];
    NSColor *br = raised ? [NSColor colorWithWhite:0.30 alpha:1.0] : [NSColor colorWithWhite:1.0 alpha:1.0];
    CGFloat w = 2.0;
    [tl setFill];
    NSRectFill(NSMakeRect(r.origin.x, NSMaxY(r)-w, r.size.width, w));   // top
    NSRectFill(NSMakeRect(r.origin.x, r.origin.y, w, r.size.height));   // left
    [br setFill];
    NSRectFill(NSMakeRect(r.origin.x, r.origin.y, r.size.width, w));    // bottom
    NSRectFill(NSMakeRect(NSMaxX(r)-w, r.origin.y, w, r.size.height));  // right
}

// A raised gray push-button with a centred black caption (Win9x / OS2 / BeOS).
- (void)drawClassicButton:(NSRect)r title:(NSString *)title gray:(CGFloat)g {
    [self fillRect:r color:rgb(g, g, g)];
    [self win3dRect:r raised:YES];
    NSDictionary *a = @{ NSFontAttributeName:_font, NSForegroundColorAttributeName:rgb(0,0,0) };
    NSSize ts = [title sizeWithAttributes:a];
    [title drawAtPoint:NSMakePoint(r.origin.x + (r.size.width-ts.width)/2.0,
                                   r.origin.y + (r.size.height-ts.height)/2.0) withAttributes:a];
}

// A small Win9x title-bar button bearing a glyph (— □ ✕).
- (void)drawWinTitleButton:(NSRect)r glyph:(NSString *)glyph {
    [self fillRect:r color:rgb(0.75,0.75,0.75)];
    [self win3dRect:r raised:YES];
    NSDictionary *a = @{ NSFontAttributeName:[NSFont boldSystemFontOfSize:r.size.height*0.5],
                         NSForegroundColorAttributeName:rgb(0,0,0) };
    NSSize ts = [glyph sizeWithAttributes:a];
    [glyph drawAtPoint:NSMakePoint(r.origin.x + (r.size.width-ts.width)/2.0,
                                   r.origin.y + (r.size.height-ts.height)/2.0 - 1) withAttributes:a];
}

// The waving four-colour Windows 95 flag (approximated as a 2×2 tile).
- (void)drawWin95Flag:(NSRect)r {
    CGFloat cw = r.size.width/2.0, ch = r.size.height/2.0, gp = MAX(0.5, cw*0.12);
    NSColor *cols[4] = { rgb(0.90,0.20,0.15), rgb(0.20,0.70,0.25),
                         rgb(0.15,0.45,0.90), rgb(0.98,0.80,0.10) };
    NSRect q[4] = {
        NSMakeRect(r.origin.x,        NSMaxY(r)-ch, cw-gp, ch-gp),       // TL red
        NSMakeRect(r.origin.x+cw,     NSMaxY(r)-ch, cw-gp, ch-gp),       // TR green
        NSMakeRect(r.origin.x,        r.origin.y,   cw-gp, ch-gp),       // BL blue
        NSMakeRect(r.origin.x+cw,     r.origin.y,   cw-gp, ch-gp),       // BR yellow
    };
    for (int i=0;i<4;i++){ [cols[i] setFill]; NSRectFill(q[i]); }
}

// A stylised rainbow Apple ( menu) drawn as six clipped horizontal stripes.
- (void)drawAppleLogo:(NSRect)r {
    NSColor *stripes[6] = { rgb(0.40,0.73,0.30), rgb(0.98,0.78,0.10),
                            rgb(0.92,0.50,0.10), rgb(0.80,0.16,0.16),
                            rgb(0.55,0.20,0.55), rgb(0.20,0.50,0.85) };
    NSBezierPath *apple = [NSBezierPath bezierPathWithOvalInRect:
                           NSMakeRect(r.origin.x, r.origin.y, r.size.width, r.size.height*0.92)];
    [NSGraphicsContext saveGraphicsState];
    [apple addClip];
    CGFloat sh = (r.size.height*0.92)/6.0;
    for (int i=0;i<6;i++){ [stripes[i] setFill];
        NSRectFill(NSMakeRect(r.origin.x, NSMaxY(r)-r.size.height*0.92 + i*sh, r.size.width, sh+0.5)); }
    [NSGraphicsContext restoreGraphicsState];
}

// ===========================================================================
#pragma mark - Windows 9x theme
// ===========================================================================

- (void)drawWin9x {
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat fs = _font.pointSize;
    NSColor *gray = rgb(0.75, 0.75, 0.75);

    [rgb(0.0, 0.50, 0.50) setFill];   // classic teal desktop
    NSRectFill(self.bounds);

    // --- Taskbar across the bottom -----------------------------------------
    CGFloat taskH = MAX(self.isPreview ? 16 : 28, fs * 1.9);
    NSRect task = NSMakeRect(0, 0, W, taskH);
    [self fillRect:task color:gray];
    [rgb(1,1,1) setFill]; NSRectFill(NSMakeRect(0, NSMaxY(task)-1, W, 1));   // top highlight

    NSRect startBtn = NSMakeRect(3, 3, fs*4.6, taskH-6);
    [self fillRect:startBtn color:gray]; [self win3dRect:startBtn raised:YES];
    CGFloat flagSz = startBtn.size.height*0.62;
    [self drawWin95Flag:NSMakeRect(startBtn.origin.x+5, startBtn.origin.y+(startBtn.size.height-flagSz)/2.0, flagSz, flagSz)];
    [@"Start" drawAtPoint:NSMakePoint(startBtn.origin.x+8+flagSz, startBtn.origin.y+(startBtn.size.height-fs)/2.0-1)
          withAttributes:@{ NSFontAttributeName:_fontTitle, NSForegroundColorAttributeName:rgb(0,0,0) }];

    // taskbar app button
    NSRect appBtn = NSMakeRect(NSMaxX(startBtn)+6, 3, fs*9, taskH-6);
    [self fillRect:appBtn color:gray]; [self win3dRect:appBtn raised:NO];
    [@"Disk Defragmenter" drawAtPoint:NSMakePoint(appBtn.origin.x+6, appBtn.origin.y+(appBtn.size.height-fs)/2.0-1)
                       withAttributes:@{ NSFontAttributeName:_font, NSForegroundColorAttributeName:rgb(0,0,0) }];

    // clock
    NSRect clock = NSMakeRect(W - fs*5.0, 3, fs*4.6, taskH-6);
    [self fillRect:clock color:gray]; [self win3dRect:clock raised:NO];
    [@"10:24 AM" drawAtPoint:NSMakePoint(clock.origin.x+8, clock.origin.y+(clock.size.height-fs)/2.0-1)
            withAttributes:@{ NSFontAttributeName:_font, NSForegroundColorAttributeName:rgb(0,0,0) }];

    // --- Window -------------------------------------------------------------
    CGFloat m = self.isPreview ? 6 : MAX(24, W*0.04);
    NSRect win = NSMakeRect(m, taskH + m*0.6, W - m*2, H - taskH - m*1.6);
    [self fillRect:win color:gray];
    [self win3dRect:win raised:YES];

    CGFloat tbH = fs * 2.1;
    NSRect tb = NSMakeRect(win.origin.x + 3, NSMaxY(win) - tbH - 3, win.size.width - 6, tbH);
    NSGradient *g = [[NSGradient alloc] initWithStartingColor:rgb(0.0,0.0,0.50)
                                                  endingColor:rgb(0.10,0.50,0.90)];
    [g drawInRect:tb angle:0.0];
    [self drawWin95Flag:NSMakeRect(tb.origin.x+5, tb.origin.y+(tbH-fs)/2.0, fs, fs)];
    [@"Disk Defragmenter — (C:)" drawAtPoint:NSMakePoint(tb.origin.x + 8 + fs, tb.origin.y + (tbH-fs)/2.0 - 1)
                              withAttributes:@{ NSFontAttributeName:_fontTitle,
                                                NSForegroundColorAttributeName:rgb(1,1,1) }];
    // window buttons: minimise, maximise, close
    CGFloat bs = tbH * 0.74;
    NSString *glyphs[3] = { @"✕", @"□", @"–" };  // ✕ □ – (right-to-left)
    for (int i = 0; i < 3; i++) {
        NSRect bb = NSMakeRect(NSMaxX(tb) - (bs + 2)*(i+1) - 2, tb.origin.y + (tbH-bs)/2.0, bs, bs);
        [self drawWinTitleButton:bb glyph:glyphs[i]];
    }

    CGFloat pad = self.isPreview ? 6 : 16;
    CGFloat botRow = self.isPreview ? 0 : fs*2.4;        // Stop/Pause buttons
    CGFloat progH  = self.isPreview ? 40 : fs*3.4;       // label + progress bar
    NSRect content = NSMakeRect(win.origin.x + pad, win.origin.y + pad,
                                win.size.width - pad*2, tb.origin.y - win.origin.y - pad*1.5);
    NSRect mapArea = NSMakeRect(content.origin.x, content.origin.y + progH + botRow,
                                content.size.width, content.size.height - progH - botRow);
    [self fillRect:mapArea color:rgb(1,1,1)];
    [self win3dRect:mapArea raised:NO];
    [self drawSquareGridInRect:NSInsetRect(mapArea, 4, 4) bevel:NO];

    // progress label + bar
    NSDictionary *blk = @{ NSFontAttributeName:_font, NSForegroundColorAttributeName:rgb(0,0,0) };
    CGFloat py = content.origin.y + botRow + progH - fs*1.5;
    [[NSString stringWithFormat:@"Defragmenting Drive C   —   %.0f%% Complete", _progress*100.0]
        drawAtPoint:NSMakePoint(content.origin.x, py) withAttributes:blk];
    NSRect trough = NSMakeRect(content.origin.x, content.origin.y + botRow + fs*0.4,
                               content.size.width, fs*1.3);
    [self fillRect:trough color:rgb(1,1,1)]; [self win3dRect:trough raised:NO];
    CGFloat seg = trough.size.height*0.7, gp = MAX(1.0, seg*0.18), cx = trough.origin.x+2;
    [rgb(0.0,0.0,0.62) setFill];
    while (cx + seg <= trough.origin.x + trough.size.width*_progress) {
        NSRectFill(NSMakeRect(cx, trough.origin.y+2, seg, trough.size.height-4)); cx += seg+gp;
    }

    if (!self.isPreview) {
        CGFloat bw = fs*5.0;
        [self drawClassicButton:NSMakeRect(content.origin.x, content.origin.y, bw, botRow-4) title:@"Stop" gray:0.75];
        [self drawClassicButton:NSMakeRect(content.origin.x+bw+8, content.origin.y, bw, botRow-4) title:@"Pause" gray:0.75];
        [self drawClassicButton:NSMakeRect(NSMaxX(content)-bw, content.origin.y, bw, botRow-4) title:@"Legend" gray:0.75];
    }
}

// ===========================================================================
#pragma mark - Classic Mac OS (Platinum) theme
// ===========================================================================

- (void)drawMacOS {
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat fs = _font.pointSize;
    [rgb(0.36, 0.51, 0.55) setFill];   // classic Mac OS teal desktop
    NSRectFill(self.bounds);

    // --- Top menu bar -------------------------------------------------------
    CGFloat mbH = MAX(self.isPreview ? 14 : 20, fs * 1.55);
    NSRect mb = NSMakeRect(0, H - mbH, W, mbH);
    [self fillRect:mb color:rgb(0.93,0.93,0.93)];
    [rgb(0,0,0) setFill]; NSRectFill(NSMakeRect(0, H - mbH, W, 1));   // bottom rule
    [self drawAppleLogo:NSMakeRect(8, mb.origin.y + (mbH-fs)/2.0, fs*0.9, fs)];
    NSDictionary *menuA = @{ NSFontAttributeName:_font, NSForegroundColorAttributeName:rgb(0,0,0) };
    NSDictionary *menuB = @{ NSFontAttributeName:_fontTitle, NSForegroundColorAttributeName:rgb(0,0,0) };
    CGFloat mx = 8 + fs*1.9;
    [@"Speed Disk" drawAtPoint:NSMakePoint(mx, mb.origin.y+(mbH-fs)/2.0-1) withAttributes:menuB];
    mx += [@"Speed Disk" sizeWithAttributes:menuB].width + fs*1.6;
    for (NSString *it in @[@"File", @"Edit", @"Disk", @"Special"]) {
        [it drawAtPoint:NSMakePoint(mx, mb.origin.y+(mbH-fs)/2.0-1) withAttributes:menuA];
        mx += [it sizeWithAttributes:menuA].width + fs*1.5;
    }
    [@"10:24 AM" drawAtPoint:NSMakePoint(W - fs*5.2, mb.origin.y+(mbH-fs)/2.0-1) withAttributes:menuA];

    // --- Window -------------------------------------------------------------
    CGFloat m = self.isPreview ? 6 : MAX(22, W*0.04);
    NSRect win = NSMakeRect(m, m, W - m*2, H - mbH - m*1.8);
    // subtle drop shadow
    [[NSColor colorWithWhite:0 alpha:0.18] setFill];
    NSRectFill(NSOffsetRect(win, 4, -4));
    [rgb(0,0,0) setStroke];
    [self fillRect:win color:rgb(0.87,0.87,0.87)];
    [self win3dRect:win raised:YES];
    [[NSBezierPath bezierPathWithRect:win] stroke];

    CGFloat tbH = fs * 1.9;
    NSRect tb = NSMakeRect(win.origin.x, NSMaxY(win) - tbH, win.size.width, tbH);
    [self fillRect:tb color:rgb(0.84,0.84,0.84)];
    NSColor *stripe = [NSColor colorWithWhite:0.66 alpha:1.0];
    for (CGFloat ly = tb.origin.y + 4; ly < NSMaxY(tb) - 3; ly += 2)
        [self strokeLineFrom:NSMakePoint(tb.origin.x+34, ly) to:NSMakePoint(NSMaxX(tb)-50, ly) color:stripe width:1.0];
    [rgb(0,0,0) setStroke]; [[NSBezierPath bezierPathWithRect:tb] stroke];

    // close box (left), zoom + collapse boxes (right)
    CGFloat box = fs*0.9, by = tb.origin.y + (tbH-box)/2.0;
    NSRect titleBoxes[3] = { NSMakeRect(tb.origin.x+9, by, box, box),
                             NSMakeRect(NSMaxX(tb)-box-9, by, box, box),
                             NSMakeRect(NSMaxX(tb)-box*2-16, by, box, box) };
    for (int i=0;i<3;i++){
        [self fillRect:titleBoxes[i] color:rgb(0.87,0.87,0.87)];
        [self win3dRect:titleBoxes[i] raised:YES];
    }
    NSString *title = @"Speed Disk — Macintosh HD";
    NSDictionary *titA = @{ NSFontAttributeName:_fontTitle, NSForegroundColorAttributeName:rgb(0,0,0) };
    NSSize ts = [title sizeWithAttributes:titA];
    NSRect tlBg = NSMakeRect((W - ts.width)/2.0 - 6, tb.origin.y + (tbH-ts.height)/2.0, ts.width + 12, ts.height);
    [self fillRect:tlBg color:rgb(0.84,0.84,0.84)];
    [title drawAtPoint:NSMakePoint((W - ts.width)/2.0, tb.origin.y + (tbH-ts.height)/2.0) withAttributes:titA];

    CGFloat pad = self.isPreview ? 6 : 16;
    CGFloat botRow = self.isPreview ? 44 : MAX(96, H*0.17);
    NSRect content = NSMakeRect(win.origin.x + pad, win.origin.y + pad,
                                win.size.width - pad*2, tb.origin.y - win.origin.y - pad*1.5);
    NSRect mapArea = NSMakeRect(content.origin.x, content.origin.y + botRow,
                                content.size.width, content.size.height - botRow);
    [self fillRect:mapArea color:rgb(1,1,1)];
    [self win3dRect:mapArea raised:NO];
    [[NSColor colorWithWhite:0.4 alpha:1.0] setStroke];
    [[NSBezierPath bezierPathWithRect:mapArea] stroke];
    [self drawSquareGridInRect:NSInsetRect(mapArea, 4, 4) bevel:NO];

    // Status + progress + legend in the bottom strip
    NSRect statusArea = NSMakeRect(content.origin.x, content.origin.y, content.size.width, botRow - pad*0.4);
    [self drawGUIStatusInRect:statusArea
                         text:rgb(0,0,0) accent:rgb(0.10,0.30,0.55)
                       trough:rgb(0.78,0.78,0.78) bar:rgb(0.20,0.55,0.90) segmented:NO];

    // Mac rounded "Stop" default button (bottom-right)
    if (!self.isPreview) {
        NSRect btn = NSMakeRect(NSMaxX(content)-fs*5.4, content.origin.y, fs*5.0, fs*2.0);
        NSBezierPath *bp = [NSBezierPath bezierPathWithRoundedRect:btn xRadius:fs*0.5 yRadius:fs*0.5];
        [rgb(0.92,0.92,0.92) setFill]; [bp fill];
        [rgb(0,0,0) setStroke]; [bp setLineWidth:2.0]; [bp stroke];
        NSDictionary *ba = @{ NSFontAttributeName:_fontTitle, NSForegroundColorAttributeName:rgb(0,0,0) };
        NSSize bs2 = [@"Stop" sizeWithAttributes:ba];
        [@"Stop" drawAtPoint:NSMakePoint(btn.origin.x+(btn.size.width-bs2.width)/2.0,
                                         btn.origin.y+(btn.size.height-bs2.height)/2.0) withAttributes:ba];
    }
}

// ===========================================================================
#pragma mark - OS/2 Warp theme
// ===========================================================================

- (void)drawOS2 {
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat fs = _font.pointSize;
    [rgb(0.20, 0.46, 0.52) setFill];   // Warp cyan desktop
    NSRectFill(self.bounds);

    // --- WarpCenter-style strip along the bottom ---------------------------
    CGFloat wcH = self.isPreview ? 0 : fs*1.9;
    if (wcH > 0) {
        NSRect wc = NSMakeRect(0, 0, W, wcH);
        [self fillRect:wc color:rgb(0.66,0.66,0.66)];
        [self bevelRect:wc raised:YES width:1.5];
        CGFloat ix = 6;
        for (int i=0;i<6;i++){
            NSRect ic = NSMakeRect(ix, 3, wcH-6, wcH-6);
            [self fillRect:ic color:rgb(0.55+0.06*i,0.5,0.7-0.05*i)]; [self bevelRect:ic raised:YES width:1.0];
            ix += wcH;
        }
        [@"10:24" drawAtPoint:NSMakePoint(W-fs*3.4, (wcH-fs)/2.0-1)
              withAttributes:@{ NSFontAttributeName:_font, NSForegroundColorAttributeName:rgb(0,0,0) }];
    }

    CGFloat m = self.isPreview ? 5 : MAX(22, W*0.04);
    NSRect win = NSMakeRect(m, wcH + m*0.6, W - m*2, H - wcH - m*1.6);
    [self fillRect:win color:rgb(0.66,0.66,0.66)];
    [self bevelRect:win raised:YES width:3.0];

    CGFloat tbH = fs * 2.1;
    NSRect tb = NSMakeRect(win.origin.x + 4, NSMaxY(win) - tbH - 4, win.size.width - 8, tbH);
    // system-menu icon (left)
    NSRect sysIcon = NSMakeRect(tb.origin.x, tb.origin.y, tbH, tbH);
    [self fillRect:sysIcon color:rgb(0.66,0.66,0.66)]; [self bevelRect:sysIcon raised:YES width:1.5];
    [rgb(0.1,0.1,0.1) setFill];
    NSRectFill(NSMakeRect(sysIcon.origin.x+sysIcon.size.width*0.28, NSMidY(sysIcon)-1.5, sysIcon.size.width*0.44, 3));
    // title bar
    NSRect titleBar = NSMakeRect(NSMaxX(sysIcon)+2, tb.origin.y, NSMaxX(tb)-NSMaxX(sysIcon)-2, tbH);
    [self fillRect:titleBar color:rgb(0.06,0.16,0.45)];   // deep OS/2 blue
    [@"GammaTech HPFS Optimizer — Drive C:" drawAtPoint:NSMakePoint(titleBar.origin.x + 8, titleBar.origin.y + (tbH-fs)/2.0 - 1)
                                          withAttributes:@{ NSFontAttributeName:_fontTitle,
                                                            NSForegroundColorAttributeName:rgb(1,1,1) }];
    // min / max buttons (right)
    CGFloat bs = tbH;
    [self fillRect:NSMakeRect(NSMaxX(tb)-bs, tb.origin.y, bs, bs) color:rgb(0.66,0.66,0.66)];
    [self bevelRect:NSMakeRect(NSMaxX(tb)-bs, tb.origin.y, bs, bs) raised:YES width:1.5];
    [self fillRect:NSMakeRect(NSMaxX(tb)-bs*2-2, tb.origin.y, bs, bs) color:rgb(0.66,0.66,0.66)];
    [self bevelRect:NSMakeRect(NSMaxX(tb)-bs*2-2, tb.origin.y, bs, bs) raised:YES width:1.5];

    CGFloat pad = self.isPreview ? 6 : 16;
    CGFloat botRow = self.isPreview ? 0 : fs*2.4;
    NSRect content = NSMakeRect(win.origin.x + pad, win.origin.y + pad,
                                win.size.width - pad*2, tb.origin.y - win.origin.y - pad*1.5);
    CGFloat statusH = self.isPreview ? 50 : MAX(80, H*0.16);
    NSRect mapArea = NSMakeRect(content.origin.x, content.origin.y + statusH + botRow,
                                content.size.width, content.size.height - statusH - botRow);
    [self fillRect:mapArea color:rgb(0.93,0.93,0.93)];
    [self bevelRect:mapArea raised:NO width:2.0];
    [self drawSquareGridInRect:NSInsetRect(mapArea, 5, 5) bevel:NO];

    NSRect statusArea = NSMakeRect(content.origin.x, content.origin.y + botRow, content.size.width, statusH - pad*0.4);
    [self drawGUIStatusInRect:statusArea
                         text:rgb(0.05,0.05,0.05) accent:rgb(0.06,0.16,0.55)
                       trough:rgb(0.5,0.5,0.5) bar:rgb(0.10,0.55,0.70) segmented:YES];

    if (!self.isPreview) {
        CGFloat bw = fs*5.5;
        [self drawClassicButton:NSMakeRect(content.origin.x, content.origin.y, bw, botRow-4) title:@"Optimize" gray:0.66];
        [self drawClassicButton:NSMakeRect(content.origin.x+bw+8, content.origin.y, bw, botRow-4) title:@"Analyze" gray:0.66];
        [self drawClassicButton:NSMakeRect(NSMaxX(content)-bw, content.origin.y, bw, botRow-4) title:@"Exit" gray:0.66];
    }
}

// ===========================================================================
#pragma mark - BeOS theme
// ===========================================================================

- (void)drawBeOS {
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat fs = _font.pointSize;
    [rgb(0.30, 0.44, 0.50) setFill];   // BeOS teal desktop
    NSRectFill(self.bounds);

    // --- Deskbar (top-right): blue B logo + clock --------------------------
    CGFloat dbH = MAX(self.isPreview ? 16 : 26, fs*1.8), dbW = fs*7.0;
    NSRect db = NSMakeRect(W - dbW, H - dbH, dbW, dbH);
    [self fillRect:db color:rgb(0.84,0.84,0.82)];
    [self bevelRect:db raised:YES width:1.5];
    NSRect logo = NSMakeRect(db.origin.x+6, db.origin.y+(dbH-fs*1.1)/2.0, fs*1.1, fs*1.1);
    [rgb(0.20,0.40,0.85) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:logo] fill];
    [@"B" drawAtPoint:NSMakePoint(logo.origin.x+logo.size.width*0.28, logo.origin.y+logo.size.height*0.06)
       withAttributes:@{ NSFontAttributeName:[NSFont boldSystemFontOfSize:fs*0.95],
                         NSForegroundColorAttributeName:rgb(1,1,1) }];
    [@"10:24 PM" drawAtPoint:NSMakePoint(NSMaxX(logo)+6, db.origin.y+(dbH-fs)/2.0-1)
            withAttributes:@{ NSFontAttributeName:_font, NSForegroundColorAttributeName:rgb(0,0,0) }];

    CGFloat m = self.isPreview ? 5 : MAX(22, W*0.045);
    CGFloat tabH = fs * 1.9;
    NSRect win = NSMakeRect(m, m, W - m*2, H - dbH - m*1.8 - tabH);

    // Signature yellow window tab (top-left, partial width)
    NSString *title = @"DriveSetup";
    NSDictionary *titA = @{ NSFontAttributeName:_fontTitle, NSForegroundColorAttributeName:rgb(0,0,0) };
    CGFloat tabW = MAX([title sizeWithAttributes:titA].width + fs*2.4, win.size.width * 0.36);
    NSRect tab = NSMakeRect(win.origin.x, NSMaxY(win), tabW, tabH);
    [self fillRect:tab color:rgb(0.98,0.83,0.10)];
    [[NSColor colorWithWhite:0.2 alpha:1.0] setStroke];
    [[NSBezierPath bezierPathWithRect:tab] stroke];
    [title drawAtPoint:NSMakePoint(tab.origin.x + fs, tab.origin.y + (tabH-fs)/2.0 - 1) withAttributes:titA];

    // Window body with the BeOS double border (yellow + gray)
    [self fillRect:win color:rgb(0.85,0.85,0.83)];
    [rgb(0.98,0.83,0.10) setStroke];
    NSBezierPath *yb = [NSBezierPath bezierPathWithRect:win]; [yb setLineWidth:2.0]; [yb stroke];
    [[NSColor colorWithWhite:0.25 alpha:1.0] setStroke];
    [[NSBezierPath bezierPathWithRect:NSInsetRect(win,1,1)] stroke];

    CGFloat pad = self.isPreview ? 6 : 16;
    CGFloat botRow = self.isPreview ? 0 : fs*2.4;
    CGFloat statusH = self.isPreview ? 50 : MAX(80, H*0.16);
    NSRect content = NSMakeRect(win.origin.x + pad, win.origin.y + pad,
                                win.size.width - pad*2, win.size.height - pad*2);
    NSRect mapArea = NSMakeRect(content.origin.x, content.origin.y + statusH + botRow,
                                content.size.width, content.size.height - statusH - botRow);
    [self fillRect:mapArea color:rgb(0.96,0.96,0.95)];
    [[NSColor colorWithWhite:0.4 alpha:1.0] setStroke];
    [[NSBezierPath bezierPathWithRect:mapArea] stroke];
    [self drawSquareGridInRect:NSInsetRect(mapArea, 4, 4) bevel:NO];

    NSRect statusArea = NSMakeRect(content.origin.x, content.origin.y + botRow, content.size.width, statusH - pad*0.4);
    [self drawGUIStatusInRect:statusArea
                         text:rgb(0.05,0.05,0.05) accent:rgb(0.20,0.40,0.85)
                       trough:rgb(0.7,0.7,0.7) bar:rgb(0.20,0.55,0.85) segmented:NO];

    if (!self.isPreview) {
        CGFloat bw = fs*6.0;
        [self drawClassicButton:NSMakeRect(content.origin.x, content.origin.y, bw, botRow-4) title:@"Defragment" gray:0.84];
        [self drawClassicButton:NSMakeRect(NSMaxX(content)-bw, content.origin.y, bw, botRow-4) title:@"Cancel" gray:0.84];
    }
}

// ===========================================================================
#pragma mark - BIOS boot screen (interlude before the first scan)
// ===========================================================================
//
// Gray text on black, like an old PC's power-on self test: the memory count
// runs up to "OK", the drives are detected one after the other, then a beep
// and the defrag look takes over. Shown once when the saver starts, only for
// the PC looks (DOS, Windows 9x, OS/2), never in the small preview. The BIOS
// name, emblem and hardware are made up — no real maker's name or logo.

#define BOOT_COLS 80
#define BOOT_ROWS 25

// Timeline in frames (30 fps); the whole screen lasts under six seconds.
enum {
    kBootHeader      = 10,   // BIOS name + emblem
    kBootCPU         = 16,
    kBootMemStart    = 22,   // memory count runs from here …
    kBootMemEnd      = 67,   // … to here, then "OK"
    kBootDetect      = 76,   // first "Detecting IDE …" line
    kBootDetectStep  = 12,   // next drive line after this many frames
    kBootDetectDelay = 6,    // the drive's answer follows its line
    kBootFloppy      = 126,
    kBootPressDel    = 136,
    kBootBeep        = 140,
    kBootEnd         = 170,  // hand over to the scan of the cluster map
};

typedef struct {
    NSString *year, *cpu, *hdd, *cdrom, *biosID;
    NSInteger memKB;
} MDBootProfile;

// Hardware that suits the era of each look.
- (MDBootProfile)bootProfile {
    switch (_theme) {
        case MacDefragThemeWin9x:
            return (MDBootProfile){ @"97", @"586-class CPU at 233MHz", @"IDE HDD 2112MB",
                                    @"ATAPI CD-ROM 24X", @"06/12/97-586-MDBIOS-2A5KD000C-00", 32768 };
        case MacDefragThemeOS2:
            return (MDBootProfile){ @"95", @"486DX4 CPU at 100MHz", @"IDE HDD 1083MB",
                                    @"ATAPI CD-ROM 4X", @"03/21/95-486-MDBIOS-2A4KD000C-00", 16384 };
        default:
            return (MDBootProfile){ @"94", @"486DX2 CPU at 66MHz", @"IDE HDD 730MB",
                                    @"None", @"11/04/94-486-MDBIOS-2A4KD000C-00", 8192 };
    }
}

- (BOOL)wantsBootScreen {
    if (self.isPreview || !_bootEnabled) return NO;
    return _theme == MacDefragThemeDOS || _theme == MacDefragThemeWin9x || _theme == MacDefragThemeOS2;
}

- (void)beginBootScreen {
    _phase       = DefragPhaseBoot;
    _phaseFrames = 0;
}

- (void)tickBoot {
    NSInteger f = _phaseFrames;
    if (f == kBootDetect + kBootDetectDelay) [[MacDefragAudio shared] tick:MDClickSeek];  // disk answers
    if (f == kBootBeep)                      [[MacDefragAudio shared] tick:MDClickBeep];
    if (f >= kBootEnd) [self resetToScanPhase];
}

- (void)drawBootScreen {
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    [rgb(0,0,0) setFill];
    NSRectFill(self.bounds);

    // An 80 × 25 text screen, scaled to fit.
    CGFloat marginX = W * 0.03, marginY = H * 0.04;
    CGFloat lh = (H - marginY * 2) / BOOT_ROWS;
    CGFloat fs = MIN((W - marginX * 2) / (BOOT_COLS * 0.602), lh / 1.25);
    if (!_bootFont || fabs(_bootFont.pointSize - fs) > 0.4) {
        _bootFont = [NSFont fontWithName:@"Menlo" size:fs]
                    ?: [NSFont monospacedSystemFontOfSize:fs weight:NSFontWeightRegular];
    }
    NSColor *gray = rgb(0.67, 0.67, 0.67);
    NSDictionary *a = @{ NSFontAttributeName: _bootFont, NSForegroundColorAttributeName: gray };
    CGFloat cw  = [@"M" sizeWithAttributes:a].width;
    CGFloat top = H - marginY;

    __block NSInteger curRow = 0, curCol = 0;   // where the blinking cursor sits
    void (^put)(NSInteger, NSString *) = ^(NSInteger row, NSString *text) {
        [text drawAtPoint:NSMakePoint(marginX, top - (row + 1) * lh) withAttributes:a];
        curRow = row; curCol = (NSInteger)text.length;
    };

    MDBootProfile p = [self bootProfile];
    NSInteger f = _phaseFrames;

    if (f >= kBootHeader) {
        put(0, @"MacDefrag Modular BIOS v4.51G, Power-On Self Test");
        put(1, [NSString stringWithFormat:@"Copyright (C) 1984-%@, MacDefrag Screen Saver", p.year]);
        [self drawBootEmblemInRect:NSMakeRect(marginX + 68 * cw, top - 4.2 * lh, 10 * cw, 4.0 * lh)
                             color:gray lineWidth:MAX(1.0, fs * 0.12)];
    }
    if (f >= kBootCPU) put(3, p.cpu);
    if (f >= kBootMemStart) {
        CGFloat t = MIN(1.0, (CGFloat)(f - kBootMemStart) / (kBootMemEnd - kBootMemStart));
        NSInteger kb = ((NSInteger)(p.memKB * t) / 16) * 16;
        put(4, [NSString stringWithFormat:@"Memory Test : %6ldK%@", (long)kb, f >= kBootMemEnd ? @" OK" : @""]);
    }
    NSString *labels[4]  = { @"Primary Master", @"Primary Slave", @"Secondary Master", @"Secondary Slave" };
    NSString *answers[4] = { p.hdd, @"None", p.cdrom, @"None" };
    for (NSInteger i = 0; i < 4; i++) {
        NSInteger start = kBootDetect + i * kBootDetectStep;
        if (f < start) break;
        NSString *line = [[NSString stringWithFormat:@"Detecting IDE %@", labels[i]]
                          stringByPaddingToLength:31 withString:@" " startingAtIndex:0];
        line = [line stringByAppendingString:@"... "];
        if (f >= start + kBootDetectDelay) line = [line stringByAppendingString:answers[i]];
        put(6 + i, line);
    }
    if (f >= kBootFloppy) put(11, @"Floppy Disk(s) : A: 1.44M, 3.5 in.");
    if (f >= kBootPressDel) {
        put(24, p.biosID);
        put(23, @"Press DEL to enter SETUP");
    }

    // Blinking text-mode cursor after the last line written.
    if ((f / 8) % 2 == 0) {
        [gray setFill];
        NSRectFill(NSMakeRect(marginX + curCol * cw, top - (curRow + 1) * lh, cw, MAX(1.0, fs * 0.15)));
    }
}

// The BIOS's own emblem (made up): a disk platter with its read/write arm.
- (void)drawBootEmblemInRect:(NSRect)r color:(NSColor *)c lineWidth:(CGFloat)lw {
    CGFloat d = MIN(r.size.width, r.size.height) * 0.9;
    NSRect platter = NSMakeRect(NSMidX(r) - d / 2.0, NSMidY(r) - d / 2.0, d, d);
    [c setStroke]; [c setFill];
    NSBezierPath *outer = [NSBezierPath bezierPathWithOvalInRect:platter];
    [outer setLineWidth:lw]; [outer stroke];
    NSBezierPath *track = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect(platter, d * 0.18, d * 0.18)];
    [track setLineWidth:lw * 0.6]; [track stroke];
    [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(platter, d * 0.42, d * 0.42)] fill];
    NSPoint pivot = NSMakePoint(NSMaxX(r) - lw, NSMinY(r) + lw);
    NSPoint head  = NSMakePoint(NSMidX(platter) + d * 0.18, NSMidY(platter) + d * 0.22);
    [self strokeLineFrom:pivot to:head color:c width:lw * 1.6];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(pivot.x - lw * 2, pivot.y - lw * 2, lw * 4, lw * 4)] fill];
}

// ===========================================================================
#pragma mark - Helpers
// ===========================================================================

- (NSInteger)countState:(BlockState)state {
    NSInteger n = 0;
    for (NSInteger i = 0; i < TOTAL_BLOCKS; i++)
        if (_blocks[i] == state) n++;
    return n;
}

- (void)strokeLineFrom:(NSPoint)a to:(NSPoint)b color:(NSColor *)c width:(CGFloat)w {
    [c setStroke];
    NSBezierPath *p = [NSBezierPath bezierPath];
    [p moveToPoint:a]; [p lineToPoint:b]; [p setLineWidth:w]; [p stroke];
}

// ===========================================================================
#pragma mark - Configuration sheet
// ===========================================================================

- (BOOL)hasConfigureSheet { return YES; }

- (NSWindow *)configureSheet {
    // Build a fresh sheet every time. Returning a cached, already-presented
    // window makes the host silently fail to show the sheet on the next open.
    CGFloat w = 360, h = 240;
    _configWindow = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, w, h)
                                                styleMask:NSWindowStyleMaskTitled
                                                  backing:NSBackingStoreBuffered
                                                    defer:NO];
    NSView *cv = _configWindow.contentView;
    CGFloat y = h - 44;

    NSTextField *header = [self labelWithText:@"MacDefrag — Settings" frame:NSMakeRect(20, y, w-40, 22)];
    header.font = [NSFont boldSystemFontOfSize:14];
    [cv addSubview:header];
    y -= 44;

    [cv addSubview:[self labelWithText:@"Theme:" frame:NSMakeRect(20, y, 70, 22)]];
    _themePopup = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(95, y-3, w-115, 26)];
    [_themePopup addItemsWithTitles:@[ @"MS-DOS (DEFRAG)", @"Windows 9x", @"Classic Mac OS",
                                       @"OS/2 Warp", @"BeOS", @"Random (each cycle)" ]];
    [_themePopup selectItemAtIndex:_themeSetting];
    [cv addSubview:_themePopup];
    y -= 36;

    _bootCheck = [[NSButton alloc] initWithFrame:NSMakeRect(93, y, w-110, 22)];
    [_bootCheck setButtonType:NSButtonTypeSwitch];
    _bootCheck.title = @"Show BIOS boot screen first";
    _bootCheck.toolTip = @"A short memory test like an old PC's when the screen saver starts. "
                         @"MS-DOS, Windows 9x and OS/2 Warp only.";
    _bootCheck.state = _bootEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    [cv addSubview:_bootCheck];
    y -= 30;

    _soundCheck = [[NSButton alloc] initWithFrame:NSMakeRect(93, y, w-110, 22)];
    [_soundCheck setButtonType:NSButtonTypeSwitch];
    _soundCheck.title = @"Play hard-disk sounds";
    _soundCheck.state = _soundEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _soundCheck.target = self; _soundCheck.action = @selector(soundToggled:);
    [cv addSubview:_soundCheck];
    y -= 36;

    [cv addSubview:[self labelWithText:@"Volume:" frame:NSMakeRect(20, y, 70, 22)]];
    _volumeSlider = [[NSSlider alloc] initWithFrame:NSMakeRect(95, y, w-115, 22)];
    _volumeSlider.minValue = 0.0; _volumeSlider.maxValue = 1.0;
    _volumeSlider.floatValue = _volume;
    _volumeSlider.enabled = _soundEnabled;
    [cv addSubview:_volumeSlider];

    NSButton *test = [[NSButton alloc] initWithFrame:NSMakeRect(20, 14, 120, 30)];
    test.title = @"Test Saver…"; test.bezelStyle = NSBezelStyleRounded;
    test.target = self; test.action = @selector(configTest:);
    [cv addSubview:test];

    NSButton *cancel = [[NSButton alloc] initWithFrame:NSMakeRect(w-200, 14, 88, 30)];
    cancel.title = @"Cancel"; cancel.bezelStyle = NSBezelStyleRounded;
    cancel.target = self; cancel.action = @selector(configCancel:);
    [cv addSubview:cancel];

    NSButton *ok = [[NSButton alloc] initWithFrame:NSMakeRect(w-104, 14, 88, 30)];
    ok.title = @"OK"; ok.bezelStyle = NSBezelStyleRounded;
    ok.keyEquivalent = @"\r";
    ok.target = self; ok.action = @selector(configOK:);
    [cv addSubview:ok];

    return _configWindow;
}

- (NSTextField *)labelWithText:(NSString *)text frame:(NSRect)f {
    NSTextField *l = [[NSTextField alloc] initWithFrame:f];
    l.stringValue = text; l.editable = NO; l.bordered = NO; l.bezeled = NO;
    l.drawsBackground = NO; l.selectable = NO;
    return l;
}

- (void)soundToggled:(NSButton *)sender {
    _volumeSlider.enabled = (sender.state == NSControlStateValueOn);
}

- (void)persistSettingsFromControls {
    _themeSetting = (MacDefragTheme)_themePopup.indexOfSelectedItem;
    _soundEnabled = (_soundCheck.state == NSControlStateValueOn);
    _volume       = _volumeSlider.floatValue;
    _bootEnabled  = (_bootCheck.state == NSControlStateValueOn);

    ScreenSaverDefaults *d = [self defaults];
    [d setInteger:_themeSetting forKey:kKeyTheme];
    [d setBool:_soundEnabled forKey:kKeySound];
    [d setFloat:_volume forKey:kKeyVolume];
    [d setBool:_bootEnabled forKey:kKeyBoot];
    [d synchronize];

    [self resolveTheme];
    // Apply the new sound setting to the (single) shared engine. If this view
    // is animating full-screen it takes effect immediately; otherwise the
    // engine simply stays stopped until the saver next runs. We never *start*
    // audio just because the sheet was used.
    if (_soundEnabled) [[MacDefragAudio shared] setVolume:_volume];
    else               [[MacDefragAudio shared] stop];
}

- (void)configOK:(id)sender {
    [self persistSettingsFromControls];
    [self closeConfigSheet];
}

// Save the current choices, dismiss the sheet, and launch the system screen
// saver runner full-screen so the user can preview the selected theme/sound.
// ScreenSaverEngine runs whichever saver is selected — MacDefrag, since that
// is the module whose options sheet this is. Move the mouse / press a key to
// exit, exactly like a real screen saver.
- (void)configTest:(id)sender {
    [self persistSettingsFromControls];
    [self closeConfigSheet];

    NSURL *engine = [NSURL fileURLWithPath:@"/System/Library/CoreServices/ScreenSaverEngine.app"];
    NSWorkspaceOpenConfiguration *cfg = [NSWorkspaceOpenConfiguration configuration];
    cfg.activates = YES;
    [[NSWorkspace sharedWorkspace] openApplicationAtURL:engine
                                          configuration:cfg
                                      completionHandler:nil];
}

- (void)configCancel:(id)sender { [self closeConfigSheet]; }

- (void)closeConfigSheet {
    NSWindow *win = _configWindow;
    if (!win) return;
    NSWindow *parent = win.sheetParent;
    if (parent) {
        [parent endSheet:win];
    } else {
        [[NSApplication sharedApplication] endSheet:win];
        [win orderOut:nil];
    }
    _configWindow = nil;
}

@end
