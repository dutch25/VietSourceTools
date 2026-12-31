#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface VieNeuEngine : NSObject

+ (instancetype)shared;
+ (NSString *)modelDirectory;

- (BOOL)isModelReady;
- (BOOL)isDownloading;
- (unsigned long long)installedModelSizeBytes;
- (void)downloadModelsWithProgress:(void (^ _Nullable)(float progress, NSString *statusText))progressBlock
                        completion:(void (^ _Nullable)(BOOL success, NSString * _Nullable errorMsg))completion;
- (void)deleteModels;

- (NSArray<NSDictionary<NSString *, NSString *> *> *)availableVoices;
- (NSString *)normalizeTextIfReady:(NSString *)text;
- (BOOL)synthesizeText:(NSString *)text
               voiceId:(NSString *)voiceId
            outWavData:(NSData * _Nullable __autoreleasing * _Nonnull)outWav
                 error:(NSString * _Nullable __autoreleasing * _Nullable)outErr;
- (void)unloadSessions;

@end

NS_ASSUME_NONNULL_END
