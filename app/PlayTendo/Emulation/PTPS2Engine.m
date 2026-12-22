// Absent de la version App Store (PLAYTENDO_APPSTORE).
#if !PLAYTENDO_APPSTORE
#import "PTPS2Engine.h"
#import "PTRumble.h"
#import <dlfcn.h>

// Fonctions du moteur, trouvées par dlsym (déclarées dans PTPS2.h).
#define PT_PS2_FUNCTIONS(X) \
    X(PTPS2Setup) X(PTPS2PickBIOS) X(PTPS2Boot) X(PTPS2GetState) X(PTPS2SetPaused) X(PTPS2Stop) \
    X(PTPS2Reset) X(PTPS2ReleaseMemory) X(PTPS2SetSpeed) X(PTPS2SetButton) X(PTPS2SetStick) X(PTPS2SaveState) X(PTPS2LoadState) \
    X(PTPS2SetImageOptions) X(PTPS2GetAspectRatio) X(PTPS2CopySnapshot) X(PTPS2CopyLastError)

typedef struct {
#define PT_FIELD(name) __typeof__(&name) name;
    PT_PS2_FUNCTIONS(PT_FIELD)
#undef PT_FIELD
} PTPS2Functions;

static PTPS2Engine *loadedEngine;
/// Échec après le chargement du moteur (dlopen réussi) : il ne se répare pas en cours de route. Les essais suivants
/// renvoient la même erreur au lieu de refaire une préparation à moitié faite.
static NSString *loadFailure;

/// Vibrations de la manette PS2 → manette de l'app (GamepadManager).
static void PTPS2Vibration(unsigned int pad, float large, float small) {
    PTRumbleSet(pad, large, small);
}

@implementation PTPS2Engine {
    PTPS2Functions _fn;
    /// Facultative (moteur Mac seulement).
    __typeof__(&PTPS2Shutdown) _shutdown;
    /// RetroAchievements (facultatives : moteur d'avant le 2026-10-24).
    __typeof__(&PTPS2SetAchievementHooks) _achievementHooks;
    __typeof__(&PTPS2ReadAchievementMemory) _achievementRead;
    /// Facultatives (moteurs compilés avant elles) : reprise au démarrage, démarrage rapide.
    __typeof__(&PTPS2SetBootOptions) _setBootOptions;
    __typeof__(&PTPS2GetBootStateResult) _bootStateResult;
    __typeof__(&PTPS2SetCheats) _setCheats;
    __typeof__(&PTPS2GetPerformance) _getPerformance;
    __typeof__(&PTPS2SetPadButton) _setPadButton;
    __typeof__(&PTPS2GetGameIdentity) _gameIdentity;
    __typeof__(&PTPS2SetPadStick) _setPadStick;
}

+ (PTPS2Engine *)loadedEngine {
    return loadedEngine;
}

+ (instancetype)loadWithFrameworkPath:(NSString *)path
                             dataRoot:(NSString *)dataRoot
                        biosDirectory:(NSString *)biosDirectory
                  memoryCardDirectory:(NSString *)memoryCardDirectory
                                error:(NSError **)error {
    NSAssert(NSThread.isMainThread, @"Moteur PS2 : préparation sur le thread principal");
    if (loadedEngine) return loadedEngine;
    if (loadFailure) return [self failWithMessage:loadFailure error:error];

    void *handle = dlopen(path.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL);
    if (!handle) {
        return [self failWithMessage:[NSString stringWithFormat:@"Impossible de charger le moteur PS2 : %s", dlerror()]
                               error:error];
    }
    PTPS2Engine *engine = [PTPS2Engine new];
#define PT_LOOKUP(name) \
    engine->_fn.name = (__typeof__(&name))dlsym(handle, #name); \
    if (!engine->_fn.name) return [self failAfterLoad:@"Moteur PS2 incomplet : " #name " manquant" error:error];
    PT_PS2_FUNCTIONS(PT_LOOKUP)
#undef PT_LOOKUP
    engine->_shutdown = (__typeof__(&PTPS2Shutdown))dlsym(handle, "PTPS2Shutdown");
    engine->_setBootOptions = (__typeof__(&PTPS2SetBootOptions))dlsym(handle, "PTPS2SetBootOptions");
    engine->_bootStateResult = (__typeof__(&PTPS2GetBootStateResult))dlsym(handle, "PTPS2GetBootStateResult");
    engine->_setCheats = (__typeof__(&PTPS2SetCheats))dlsym(handle, "PTPS2SetCheats");
    engine->_getPerformance = (__typeof__(&PTPS2GetPerformance))dlsym(handle, "PTPS2GetPerformance");
    engine->_setPadButton = (__typeof__(&PTPS2SetPadButton))dlsym(handle, "PTPS2SetPadButton");
    engine->_gameIdentity = (__typeof__(&PTPS2GetGameIdentity))dlsym(handle, "PTPS2GetGameIdentity");
    engine->_achievementHooks = (__typeof__(&PTPS2SetAchievementHooks))dlsym(handle, "PTPS2SetAchievementHooks");
    engine->_achievementRead = (__typeof__(&PTPS2ReadAchievementMemory))dlsym(handle, "PTPS2ReadAchievementMemory");
    engine->_setPadStick = (__typeof__(&PTPS2SetPadStick))dlsym(handle, "PTPS2SetPadStick");
    __typeof__(&PTPS2SetVibrationHandler) setVibration = dlsym(handle, "PTPS2SetVibrationHandler");
    if (setVibration) setVibration(PTPS2Vibration);

    void *view = engine->_fn.PTPS2Setup(dataRoot.fileSystemRepresentation, biosDirectory.fileSystemRepresentation,
                                        memoryCardDirectory.fileSystemRepresentation);
    if (!view) return [self failAfterLoad:@"Le moteur PS2 n'a pas pu démarrer." error:error];
    engine->_renderView = (__bridge PTPlatformView *)view;
    loadedEngine = engine;
    return engine;
}

+ (id)failAfterLoad:(NSString *)message error:(NSError **)error {
    loadFailure = [message stringByAppendingString:@" Relance PlayTendo pour réessayer."];
    return [self failWithMessage:loadFailure error:error];
}

+ (id)failWithMessage:(NSString *)message error:(NSError **)error {
    if (error) *error = [NSError errorWithDomain:@"PlayTendo" code:2 userInfo:@{NSLocalizedDescriptionKey: message}];
    return nil;
}

- (PTPS2State)state {
    return _fn.PTPS2GetState();
}

- (NSString *)pickBIOS {
    return [self takeString:_fn.PTPS2PickBIOS()];
}

- (BOOL)setBootState:(NSString *)statePath fastBoot:(BOOL)fastBoot {
    if (!_setBootOptions) return NO;
    _setBootOptions(statePath.length > 0 ? statePath.fileSystemRepresentation : NULL, fastBoot);
    return YES;
}

- (NSInteger)bootStateResult {
    return _bootStateResult ? _bootStateResult() : -1;
}

- (BOOL)bootGameAtPath:(NSString *)path {
    return _fn.PTPS2Boot(path.fileSystemRepresentation);
}

- (void)setPaused:(BOOL)paused {
    _fn.PTPS2SetPaused(paused);
}

- (void)stop {
    _fn.PTPS2Stop();
}

- (void)reset {
    _fn.PTPS2Reset();
}

- (void)releaseMemory {
    _fn.PTPS2ReleaseMemory();
}

- (void)setSpeed:(double)factor {
    _fn.PTPS2SetSpeed((float)factor);
}

- (void)setButton:(NSInteger)button pressed:(BOOL)pressed {
    _fn.PTPS2SetButton((int)button, pressed);
}

- (void)setStick:(int)stick x:(float)x y:(float)y {
    _fn.PTPS2SetStick(stick, x, y);
}

- (BOOL)saveStateToPath:(NSString *)path {
    return _fn.PTPS2SaveState(path.fileSystemRepresentation);
}

- (BOOL)loadStateFromPath:(NSString *)path {
    return _fn.PTPS2LoadState(path.fileSystemRepresentation);
}

- (void)setButton:(NSInteger)button pressed:(BOOL)pressed player:(NSInteger)player {
    if (player == 0) {
        [self setButton:button pressed:pressed];
    } else if (_setPadButton) {
        _setPadButton((int)player, (int)button, pressed);
    }
}

- (void)setStick:(int)stick x:(float)x y:(float)y player:(NSInteger)player {
    if (player == 0) {
        [self setStick:stick x:x y:y];
    } else if (_setPadStick) {
        _setPadStick((int)player, stick, x, y);
    }
}

- (nullable NSString *)gameSerial:(uint32_t *)crc {
    char serial[64] = {0};
    unsigned int value = 0;
    if (!_gameIdentity || !_gameIdentity(serial, sizeof serial, &value)) return nil;
    *crc = value;
    return @(serial);
}

- (BOOL)getFPS:(double *)fps speed:(double *)speed {
    float f = 0, s = 0;
    if (!_getPerformance || !_getPerformance(&f, &s)) return NO;
    *fps = f;
    *speed = s;
    return YES;
}

- (void)setCheats:(NSString *)pnach {
    if (_setCheats) _setCheats(pnach.UTF8String);
}

- (void)setImageUpscale:(NSInteger)upscale smoothing:(BOOL)smoothing widescreen:(BOOL)widescreen {
    _fn.PTPS2SetImageOptions((int)upscale, smoothing, widescreen);
}

- (void)shutdown {
    if (_shutdown) _shutdown();
}

- (float)aspectRatio {
    return _fn.PTPS2GetAspectRatio();
}

- (PTPlatformImage *)snapshot {
    int width = 0, height = 0;
    void *pixels = _fn.PTPS2CopySnapshot(&width, &height);
    if (!pixels) return nil;
    NSData *data = [NSData dataWithBytesNoCopy:pixels length:(size_t)width * height * 4 freeWhenDone:YES];
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGImageRef image = CGImageCreate(width, height, 8, 32, (size_t)width * 4, space,
                                     (CGBitmapInfo)kCGImageAlphaNoneSkipLast, provider, NULL, false,
                                     kCGRenderingIntentDefault);
    CGColorSpaceRelease(space);
    CGDataProviderRelease(provider);
    if (!image) return nil;
    PTPlatformImage *result = PTPlatformImageWithCGImage(image);
    CGImageRelease(image);
    return result;
}

- (NSString *)lastError {
    return [self takeString:_fn.PTPS2CopyLastError()];
}

/// Chaîne C allouée par le moteur (malloc) → NSString, puis libérée.
- (NSString *)takeString:(char *)string {
    if (!string) return nil;
    NSString *result = [NSString stringWithUTF8String:string];
    free(string);
    return result;
}

#pragma mark RetroAchievements

- (BOOL)setAchievementFrame:(void (*)(void))frame game:(void (*)(const char *_Nullable))game {
    if (!_achievementHooks || !_achievementRead) return NO;
    _achievementHooks(frame, game);
    return YES;
}

- (uint32_t (*)(uint32_t, uint8_t *, uint32_t))achievementReader {
    return _achievementRead;
}

@end
#endif
