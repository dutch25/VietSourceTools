#import "VieNeuEngine.h"
#include "sea_g2p.h"
#include <onnxruntime_cxx_api.h>
#include <Accelerate/Accelerate.h>
#include <zlib.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <memory>
#include <mutex>
#include <numeric>
#include <random>
#include <string>
#include <unordered_map>
#include <vector>

namespace {

// ─────────────────────────────────────────────────────────────────────────────
// Minimal .npz (ZIP + zlib) + .npy loader
// ─────────────────────────────────────────────────────────────────────────────
struct NpyArray {
    std::vector<int64_t> shape;
    std::vector<float> data;
};

static uint16_t rd16(const uint8_t *p) { return (uint16_t)p[0] | ((uint16_t)p[1] << 8); }
static uint32_t rd32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static bool parseNpy(const uint8_t *buf, size_t len, NpyArray &out) {
    if (len < 10 || memcmp(buf, "\x93NUMPY", 6) != 0) return false;
    uint8_t major = buf[6];
    size_t hlen = 0, pos = 0;
    if (major == 1) {
        hlen = rd16(buf + 8);
        pos = 10;
    } else {
        if (len < 12) return false;
        hlen = rd32(buf + 8);
        pos = 12;
    }
    if (pos + hlen > len) return false;
    std::string hdr((const char *)(buf + pos), hlen);
    size_t dataOff = pos + hlen;

    // Parse descr: '<f4' or '<f2' or '<f8'
    bool isF32 = (hdr.find("'<f4'") != std::string::npos || hdr.find("\"<f4\"") != std::string::npos || hdr.find("'f4'") != std::string::npos);
    bool isF64 = (hdr.find("'<f8'") != std::string::npos || hdr.find("\"<f8\"") != std::string::npos);
    bool isF16 = (hdr.find("'<f2'") != std::string::npos || hdr.find("\"<f2\"") != std::string::npos);

    // Parse shape: (d0, d1, ...)
    size_t sp = hdr.find("'shape'");
    if (sp == std::string::npos) sp = hdr.find("\"shape\"");
    if (sp == std::string::npos) return false;
    size_t lp = hdr.find('(', sp), rp = hdr.find(')', lp);
    if (lp == std::string::npos || rp == std::string::npos) return false;
    out.shape.clear();
    std::string sstr = hdr.substr(lp + 1, rp - lp - 1);
    size_t cur = 0;
    while (cur < sstr.size()) {
        while (cur < sstr.size() && (sstr[cur] == ' ' || sstr[cur] == ',')) cur++;
        if (cur >= sstr.size()) break;
        size_t nxt = cur;
        while (nxt < sstr.size() && isdigit((unsigned char)sstr[nxt])) nxt++;
        if (nxt > cur) out.shape.push_back(std::stoll(sstr.substr(cur, nxt - cur)));
        cur = nxt + 1;
    }
    size_t count = 1;
    for (int64_t d : out.shape) count *= (size_t)d;
    out.data.resize(count);

    const uint8_t *raw = buf + dataOff;
    size_t rem = len - dataOff;
    if (isF32 && rem >= count * 4) {
        memcpy(out.data.data(), raw, count * 4);
        return true;
    } else if (isF64 && rem >= count * 8) {
        const double *d = (const double *)raw;
        for (size_t i = 0; i < count; i++) out.data[i] = (float)d[i];
        return true;
    } else if (isF16 && rem >= count * 2) {
        const uint16_t *h = (const uint16_t *)raw;
        for (size_t i = 0; i < count; i++) {
            uint16_t v = h[i];
            uint32_t s = (v & 0x8000u) << 16;
            uint32_t e = (v >> 10) & 0x1Fu;
            uint32_t m = v & 0x03FFu;
            uint32_t f = 0;
            if (e == 0) {
                if (m != 0) {
                    e = 1;
                    while ((m & 0x0400u) == 0) { m <<= 1; e--; }
                    m &= 0x03FFu;
                    f = s | ((e + 112) << 23) | (m << 13);
                } else {
                    f = s;
                }
            } else if (e == 31) {
                f = s | 0x7F800000u | (m << 13);
            } else {
                f = s | ((e + 112) << 23) | (m << 13);
            }
            float fv;
            memcpy(&fv, &f, 4);
            out.data[i] = fv;
        }
        return true;
    }
    return false;
}

static bool loadNpzFile(const std::string &path, std::unordered_map<std::string, NpyArray> &arrays) {
    std::ifstream ifs(path, std::ios::binary | std::ios::ate);
    if (!ifs) return false;
    size_t sz = (size_t)ifs.tellg();
    ifs.seekg(0);
    std::vector<uint8_t> zip(sz);
    if (!ifs.read((char *)zip.data(), sz)) return false;

    // Locate End of Central Directory (PK\x05\x06)
    size_t eocd = std::string::npos;
    size_t minOff = (sz > 65558) ? (sz - 65558) : 0;
    for (size_t i = sz - 22; i >= minOff; i--) {
        if (zip[i] == 0x50 && zip[i + 1] == 0x4b && zip[i + 2] == 0x05 && zip[i + 3] == 0x06) {
            eocd = i;
            break;
        }
        if (i == 0) break;
    }
    if (eocd == std::string::npos) return false;
    uint16_t entries = rd16(&zip[eocd + 10]);
    uint32_t cdOff = rd32(&zip[eocd + 16]);
    size_t p = cdOff;

    for (uint16_t ei = 0; ei < entries && p + 46 <= sz; ei++) {
        if (rd32(&zip[p]) != 0x02014b50) break;
        uint16_t method = rd16(&zip[p + 10]);
        uint32_t compSz = rd32(&zip[p + 20]);
        uint32_t uncompSz = rd32(&zip[p + 24]);
        uint16_t nameLen = rd16(&zip[p + 28]);
        uint16_t extraLen = rd16(&zip[p + 30]);
        uint16_t commLen = rd16(&zip[p + 32]);
        uint32_t lfhOff = rd32(&zip[p + 42]);
        std::string name((const char *)&zip[p + 46], nameLen);
        p += 46 + nameLen + extraLen + commLen;

        if (lfhOff + 30 > sz || rd32(&zip[lfhOff]) != 0x04034b50) continue;
        uint16_t lNameLen = rd16(&zip[lfhOff + 26]);
        uint16_t lExtraLen = rd16(&zip[lfhOff + 28]);
        size_t dataStart = lfhOff + 30 + lNameLen + lExtraLen;
        if (dataStart + compSz > sz) continue;

        std::vector<uint8_t> raw;
        if (method == 0) {
            raw.assign(&zip[dataStart], &zip[dataStart + uncompSz]);
        } else if (method == 8) {
            raw.resize(uncompSz);
            z_stream zs{};
            zs.next_in = (Bytef *)&zip[dataStart];
            zs.avail_in = (uInt)compSz;
            zs.next_out = (Bytef *)raw.data();
            zs.avail_out = (uInt)uncompSz;
            if (inflateInit2(&zs, -MAX_WBITS) != Z_OK) continue;
            int ret = inflate(&zs, Z_FINISH);
            inflateEnd(&zs);
            if (ret != Z_STREAM_END) continue;
        } else {
            continue;
        }

        if (name.size() > 4 && name.substr(name.size() - 4) == ".npy") {
            name = name.substr(0, name.size() - 4);
        }
        NpyArray arr;
        if (parseNpy(raw.data(), raw.size(), arr)) {
            arrays[name] = std::move(arr);
        }
    }
    return !arrays.empty();
}

// ─────────────────────────────────────────────────────────────────────────────
// ByteLevel BPE Tokenizer (mirrors HuggingFace tokenizer.json)
// ─────────────────────────────────────────────────────────────────────────────
class ByteLevelBPETokenizer {
public:
    std::unordered_map<std::string, int64_t> vocab;
    std::unordered_map<std::string, int> mergeRanks;
    std::vector<std::pair<std::string, int64_t>> specialTokens;
    std::string byteToUtf8[256];
    int64_t unkId = 43;

    static std::string codepointToUtf8(uint32_t cp) {
        std::string s;
        if (cp < 0x80) {
            s.push_back((char)cp);
        } else if (cp < 0x800) {
            s.push_back((char)(0xC0 | (cp >> 6)));
            s.push_back((char)(0x80 | (cp & 0x3F)));
        } else {
            s.push_back((char)(0xE0 | (cp >> 12)));
            s.push_back((char)(0x80 | ((cp >> 6) & 0x3F)));
            s.push_back((char)(0x80 | (cp & 0x3F)));
        }
        return s;
    }

    bool loadFromFile(NSString *path, int64_t fallbackUnk) {
        unkId = fallbackUnk;
        NSData *data = [NSData dataWithContentsOfFile:path];
        if (!data) return false;
        NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![root isKindOfClass:[NSDictionary class]]) return false;

        // Build GPT-2 bytes_to_unicode table
        std::vector<int> bs;
        for (int i = 33; i <= 126; i++) bs.push_back(i);
        for (int i = 161; i <= 172; i++) bs.push_back(i);
        for (int i = 174; i <= 255; i++) bs.push_back(i);
        std::vector<int> cs = bs;
        int n = 0;
        for (int b = 0; b < 256; b++) {
            if (std::find(bs.begin(), bs.end(), b) == bs.end()) {
                bs.push_back(b);
                cs.push_back(256 + n++);
            }
        }
        for (size_t i = 0; i < bs.size(); i++) {
            byteToUtf8[bs[i]] = codepointToUtf8((uint32_t)cs[i]);
        }

        vocab.clear();
        NSDictionary *vdict = root[@"model"][@"vocab"];
        if ([vdict isKindOfClass:[NSDictionary class]]) {
            for (NSString *k in vdict) {
                vocab[k.UTF8String] = [vdict[k] longLongValue];
            }
        }

        specialTokens.clear();
        NSArray *added = root[@"added_tokens"];
        if ([added isKindOfClass:[NSArray class]]) {
            for (NSDictionary *tok in added) {
                NSString *c = tok[@"content"];
                NSNumber *tid = tok[@"id"];
                if (c.length > 0 && tid) {
                    vocab[c.UTF8String] = tid.longLongValue;
                    specialTokens.push_back({c.UTF8String, tid.longLongValue});
                }
            }
            std::sort(specialTokens.begin(), specialTokens.end(), [](const auto &a, const auto &b) {
                return a.first.size() > b.first.size();
            });
        }

        mergeRanks.clear();
        NSArray *merges = root[@"model"][@"merges"];
        if ([merges isKindOfClass:[NSArray class]]) {
            int rank = 0;
            for (id m in merges) {
                if ([m isKindOfClass:[NSString class]]) {
                    mergeRanks[((NSString *)m).UTF8String] = rank++;
                } else if ([m isKindOfClass:[NSArray class]] && ((NSArray *)m).count >= 2) {
                    std::string key = std::string([((NSArray *)m)[0] UTF8String]) + " " + [((NSArray *)m)[1] UTF8String];
                    mergeRanks[key] = rank++;
                }
            }
        }
        return !vocab.empty();
    }

    static std::vector<std::string> splitUtf8Chars(const std::string &s) {
        std::vector<std::string> out;
        size_t i = 0;
        while (i < s.size()) {
            uint8_t c = (uint8_t)s[i];
            size_t len = 1;
            if ((c & 0xE0) == 0xC0) len = 2;
            else if ((c & 0xF0) == 0xE0) len = 3;
            else if ((c & 0xF8) == 0xF0) len = 4;
            if (i + len > s.size()) len = s.size() - i;
            out.push_back(s.substr(i, len));
            i += len;
        }
        return out;
    }

    std::vector<int64_t> bpeWord(const std::string &rawBytes) const {
        std::string mapped;
        for (uint8_t b : rawBytes) mapped += byteToUtf8[b];
        std::vector<std::string> word = splitUtf8Chars(mapped);
        if (word.empty()) return {};

        while (word.size() > 1) {
            int bestRank = INT_MAX;
            size_t bestIdx = SIZE_MAX;
            for (size_t i = 0; i + 1 < word.size(); i++) {
                auto it = mergeRanks.find(word[i] + " " + word[i + 1]);
                if (it != mergeRanks.end() && it->second < bestRank) {
                    bestRank = it->second;
                    bestIdx = i;
                }
            }
            if (bestIdx == SIZE_MAX) break;
            std::vector<std::string> next;
            next.reserve(word.size() - 1);
            for (size_t i = 0; i < word.size(); i++) {
                if (i + 1 < word.size() && word[i] == word[bestIdx] && word[i + 1] == word[bestIdx + 1]) {
                    next.push_back(word[i] + word[i + 1]);
                    i++;
                } else {
                    next.push_back(word[i]);
                }
            }
            word = std::move(next);
        }

        std::vector<int64_t> ids;
        ids.reserve(word.size());
        for (const auto &tok : word) {
            auto it = vocab.find(tok);
            ids.push_back(it != vocab.end() ? it->second : unkId);
        }
        return ids;
    }

    std::vector<int64_t> encode(NSString *input) const {
        NSString *nfc = [input precomposedStringWithCanonicalMapping];
        std::string s = nfc.UTF8String ?: "";
        std::vector<int64_t> out;

        // Split around special tokens first, then GPT-2 regex pre-tokenization
        static NSRegularExpression *gpt2Re = nil;
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            NSString *pat = @"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\\r\\n\\p{L}\\p{N}]?\\p{L}+|\\p{N}| ?[^\\s\\p{L}\\p{N}]+[\\r\\n]*|\\s*[\\r\\n]+|\\s+(?!\\S)|\\s+";
            gpt2Re = [NSRegularExpression regularExpressionWithPattern:pat options:0 error:nil];
        });

        size_t pos = 0;
        while (pos < s.size()) {
            size_t nextSpecPos = std::string::npos;
            const std::pair<std::string, int64_t> *matchedSpec = nullptr;
            for (const auto &sp : specialTokens) {
                size_t f = s.find(sp.first, pos);
                if (f != std::string::npos && f < nextSpecPos) {
                    nextSpecPos = f;
                    matchedSpec = &sp;
                }
            }
            size_t chunkEnd = (nextSpecPos == std::string::npos) ? s.size() : nextSpecPos;
            if (chunkEnd > pos) {
                NSString *sub = [[NSString alloc] initWithBytes:s.data() + pos length:(chunkEnd - pos) encoding:NSUTF8StringEncoding];
                if (sub.length > 0 && gpt2Re) {
                    NSArray<NSTextCheckingResult *> *matches = [gpt2Re matchesInString:sub options:0 range:NSMakeRange(0, sub.length)];
                    for (NSTextCheckingResult *m in matches) {
                        NSString *piece = [sub substringWithRange:m.range];
                        std::string pb = piece.UTF8String ?: "";
                        auto ids = bpeWord(pb);
                        out.insert(out.end(), ids.begin(), ids.end());
                    }
                }
            }
            if (matchedSpec) {
                out.push_back(matchedSpec->second);
                pos = nextSpecPos + matchedSpec->first.size();
            } else {
                pos = chunkEnd;
            }
        }
        return out;
    }
};

struct VoicePreset {
    std::string name;
    std::string label;
    int featured = 999;
    std::vector<float> speakerEmb;
    std::vector<int64_t> refCodes; // flat (T_ref * 16)
    int64_t tRef = 0;
};

static NSData *pcmFloatToWavData(const float *samples, size_t count, uint32_t sampleRate) {
    uint32_t dataBytes = (uint32_t)(count * sizeof(int16_t));
    uint32_t riffSize = 36 + dataBytes;
    NSMutableData *wav = [NSMutableData dataWithCapacity:44 + dataBytes];

    auto appendU32 = [&](uint32_t v) { [wav appendBytes:&v length:4]; };
    auto appendU16 = [&](uint16_t v) { [wav appendBytes:&v length:2]; };

    [wav appendBytes:"RIFF" length:4];
    appendU32(riffSize);
    [wav appendBytes:"WAVE" length:4];
    [wav appendBytes:"fmt " length:4];
    appendU32(16);
    appendU16(1); // PCM
    appendU16(1); // Mono
    appendU32(sampleRate);
    appendU32(sampleRate * 2);
    appendU16(2);
    appendU16(16);
    [wav appendBytes:"data" length:4];
    appendU32(dataBytes);

    std::vector<int16_t> pcm(count);
    for (size_t i = 0; i < count; i++) {
        float x = std::max(-1.0f, std::min(1.0f, samples[i]));
        pcm[i] = (int16_t)lrintf(x * 32767.0f);
    }
    [wav appendBytes:pcm.data() length:dataBytes];
    return wav;
}

} // namespace

// ─────────────────────────────────────────────────────────────────────────────
// VieNeuEngine Objective-C++ Implementation
// ─────────────────────────────────────────────────────────────────────────────
@interface VieNeuEngine () {
    std::mutex _engineMutex;
    std::mutex _downloadMutex;
    BOOL _downloading;

    sea_g2p *_g2p;
    ByteLevelBPETokenizer _tokenizer;

    std::unique_ptr<Ort::Env> _ortEnv;
    std::unique_ptr<Ort::Session> _sessPrefill;
    std::unique_ptr<Ort::Session> _sessDecode;
    std::unique_ptr<Ort::Session> _sessAcoustic;
    std::unique_ptr<Ort::Session> _sessCodec;
    BOOL _loaded;

    // Config
    int64_t _nVq;
    int64_t _hidden;
    int64_t _L;
    int64_t _Lloc;
    int64_t _nHloc;
    int64_t _hdloc;
    int64_t _audioPad;
    int64_t _tps;
    int64_t _tpe;
    int64_t _sgs;
    int64_t _eosSpeech;
    int64_t _refSlot;
    int64_t _defaultStyleId;
    int64_t _textVocab;
    int64_t _audioVocab;
    float _xvecLnEps;

    // Heads / Embeddings
    std::vector<float> _textEmb;    // (Vt, H)
    std::vector<float> _audioEmb;   // (n_vq, Va, H)
    std::vector<float> _xvecW;      // (H, spk_dim)
    std::vector<float> _xvecB;      // (H)
    std::vector<float> _xvecLnW;    // (H)
    std::vector<float> _xvecLnB;    // (H)
    int64_t _spkDim;

    std::vector<VoicePreset> _voices;
    std::mt19937 _rng;
}
@end

@implementation VieNeuEngine

+ (instancetype)shared {
    static VieNeuEngine *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[VieNeuEngine alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _g2p = nullptr;
        _loaded = NO;
        _downloading = NO;
        _rng.seed((uint32_t)arc4random());
    }
    return self;
}

- (void)dealloc {
    [self unloadSessions];
}

+ (NSString *)modelDirectory {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *docs = paths.firstObject ?: NSTemporaryDirectory();
    return [docs stringByAppendingPathComponent:@"VietSourceTools/vieneu-v3"];
}

+ (NSArray<NSDictionary<NSString *, NSString *> *> *)requiredArtifacts {
    return @[
        @{@"name": @"sea_g2p.bin",
          @"url": @"https://github.com/pnnbao97/sea-g2p/releases/download/v0.13.1/sea_g2p.bin"},
        @{@"name": @"voices_v3_turbo.json",
          @"url": @"https://raw.githubusercontent.com/pnnbao97/VieNeu-TTS/main/src/vieneu/assets/voices_v3_turbo.json"},
        @{@"name": @"config.json",
          @"url": @"https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo/resolve/main/onnx_int8/config.json"},
        @{@"name": @"tokenizer.json",
          @"url": @"https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo/resolve/main/onnx_int8/tokenizer.json"},
        @{@"name": @"vieneu_prefill.onnx",
          @"url": @"https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo/resolve/main/onnx_int8/vieneu_prefill.onnx"},
        @{@"name": @"vieneu_decode_step.onnx",
          @"url": @"https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo/resolve/main/onnx_int8/vieneu_decode_step.onnx"},
        @{@"name": @"vieneu_acoustic_cached.onnx",
          @"url": @"https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo/resolve/main/onnx_int8/vieneu_acoustic_cached.onnx"},
        @{@"name": @"vieneu_backbone_shared.data",
          @"url": @"https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo/resolve/main/onnx_int8/vieneu_backbone_shared.data"},
        @{@"name": @"vieneu_v3_heads.npz",
          @"url": @"https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo/resolve/main/onnx_int8/vieneu_v3_heads.npz"},
        @{@"name": @"moss_audio_tokenizer_decode_full.onnx",
          @"url": @"https://huggingface.co/OpenMOSS-Team/MOSS-Audio-Tokenizer-Nano-ONNX/resolve/main/moss_audio_tokenizer_decode_full.onnx"},
        @{@"name": @"moss_audio_tokenizer_decode_shared.data",
          @"url": @"https://huggingface.co/OpenMOSS-Team/MOSS-Audio-Tokenizer-Nano-ONNX/resolve/main/moss_audio_tokenizer_decode_shared.data"},
    ];
}

- (BOOL)isModelReady {
    NSString *dir = [VieNeuEngine modelDirectory];
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSDictionary *item in [VieNeuEngine requiredArtifacts]) {
        NSString *p = [dir stringByAppendingPathComponent:item[@"name"]];
        NSDictionary *attrs = [fm attributesOfItemAtPath:p error:nil];
        if (!attrs || [attrs fileSize] < 64) return NO;
    }
    return YES;
}

- (BOOL)isDownloading {
    return _downloading;
}

- (unsigned long long)installedModelSizeBytes {
    NSString *dir = [VieNeuEngine modelDirectory];
    NSFileManager *fm = [NSFileManager defaultManager];
    unsigned long long total = 0;
    for (NSDictionary *item in [VieNeuEngine requiredArtifacts]) {
        NSDictionary *attrs = [fm attributesOfItemAtPath:[dir stringByAppendingPathComponent:item[@"name"]] error:nil];
        total += [attrs fileSize];
    }
    return total;
}

- (void)deleteModels {
    [self unloadSessions];
    [[NSFileManager defaultManager] removeItemAtPath:[VieNeuEngine modelDirectory] error:nil];
}

- (void)unloadSessions {
    std::lock_guard<std::mutex> lk(_engineMutex);
    _sessPrefill.reset();
    _sessDecode.reset();
    _sessAcoustic.reset();
    _sessCodec.reset();
    _ortEnv.reset();
    if (_g2p) {
        sea_g2p_close(_g2p);
        _g2p = nullptr;
    }
    _textEmb.clear();
    _audioEmb.clear();
    _xvecW.clear();
    _loaded = NO;
}

- (void)downloadModelsWithProgress:(void (^)(float, NSString *))progressBlock
                        completion:(void (^)(BOOL, NSString * _Nullable))completion {
    {
        std::lock_guard<std::mutex> lk(_downloadMutex);
        if (_downloading) {
            if (completion) completion(NO, @"Already downloading");
            return;
        }
        _downloading = YES;
    }

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *dir = [VieNeuEngine modelDirectory];
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];

        NSArray<NSDictionary<NSString *, NSString *> *> *items = [VieNeuEngine requiredArtifacts];
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.timeoutIntervalForRequest = 60.0;
        cfg.timeoutIntervalForResource = 600.0;
        NSURLSession *sess = [NSURLSession sessionWithConfiguration:cfg];

        NSUInteger totalCount = items.count;
        for (NSUInteger i = 0; i < totalCount; i++) {
            NSString *name = items[i][@"name"];
            NSString *urlStr = items[i][@"url"];
            NSString *dest = [dir stringByAppendingPathComponent:name];
            NSDictionary *attrs = [fm attributesOfItemAtPath:dest error:nil];
            if (attrs && [attrs fileSize] > 64) {
                if (progressBlock) {
                    float p = (float)(i + 1) / (float)totalCount;
                    dispatch_async(dispatch_get_main_queue(), ^{
                        progressBlock(p, [NSString stringWithFormat:@"(%lu/%lu) %@", (unsigned long)(i + 1), (unsigned long)totalCount, name]);
                    });
                }
                continue;
            }

            if (progressBlock) {
                float p = (float)i / (float)totalCount;
                dispatch_async(dispatch_get_main_queue(), ^{
                    progressBlock(p, [NSString stringWithFormat:@"(%lu/%lu) %@", (unsigned long)(i + 1), (unsigned long)totalCount, name]);
                });
            }

            __block BOOL stepOK = NO;
            __block NSString *stepErr = nil;
            dispatch_semaphore_t sem = dispatch_semaphore_create(0);
            NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:urlStr]];
            NSURLSessionDownloadTask *dl = [sess downloadTaskWithRequest:req completionHandler:^(NSURL *loc, NSURLResponse *resp, NSError *err) {
                NSHTTPURLResponse *http = (NSHTTPURLResponse *)resp;
                if (!err && http.statusCode >= 200 && http.statusCode < 300 && loc) {
                    [fm removeItemAtPath:dest error:nil];
                    NSError *mvErr = nil;
                    if ([fm moveItemAtURL:loc toURL:[NSURL fileURLWithPath:dest] error:&mvErr]) {
                        stepOK = YES;
                    } else {
                        stepErr = mvErr.localizedDescription;
                    }
                } else {
                    stepErr = err.localizedDescription ?: [NSString stringWithFormat:@"HTTP %ld (%@)", (long)http.statusCode, name];
                }
                dispatch_semaphore_signal(sem);
            }];
            [dl resume];
            dispatch_semaphore_wait(sem, DISPATCH_TIME_FOREVER);

            if (!stepOK) {
                [sess invalidateAndCancel];
                self->_downloading = NO;
                if (completion) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        completion(NO, stepErr ?: @"Download failed");
                    });
                }
                return;
            }
        }

        [sess finishTasksAndInvalidate];
        self->_downloading = NO;
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(YES, nil);
            });
        }
    });
}

- (void)loadVoicesIfNeededFromDir:(NSString *)dir {
    if (!_voices.empty()) return;
    NSData *vData = [NSData dataWithContentsOfFile:[dir stringByAppendingPathComponent:@"voices_v3_turbo.json"]];
    if (!vData) return;
    NSDictionary *root = [NSJSONSerialization JSONObjectWithData:vData options:0 error:nil];
    NSDictionary *presets = root[@"presets"];
    if (![presets isKindOfClass:[NSDictionary class]]) return;

    _voices.clear();
    for (NSString *name in presets) {
        NSDictionary *entry = presets[name];
        if (![entry isKindOfClass:[NSDictionary class]]) continue;
        VoicePreset vp;
        vp.name = name.UTF8String;
        NSString *gender = entry[@"gender"] ?: @"";
        NSString *region = entry[@"region"] ?: @"";
        NSString *style = entry[@"style"] ?: @"";
        NSString *lbl = [NSString stringWithFormat:@"%@ (%@ · %@ · %@)", name, gender, region, style];
        vp.label = lbl.UTF8String;
        vp.featured = entry[@"featured"] ? [entry[@"featured"] intValue] : 999;

        NSArray *emb = entry[@"speaker_emb"];
        if ([emb isKindOfClass:[NSArray class]]) {
            vp.speakerEmb.reserve(emb.count);
            for (NSNumber *n in emb) vp.speakerEmb.push_back(n.floatValue);
        }
        NSArray *codes = entry[@"codes"];
        if ([codes isKindOfClass:[NSArray class]] && codes.count > 0) {
            vp.tRef = (int64_t)codes.count;
            for (NSArray *row in codes) {
                if ([row isKindOfClass:[NSArray class]]) {
                    for (NSNumber *c in row) vp.refCodes.push_back(c.longLongValue);
                }
            }
        }
        if (!vp.speakerEmb.empty()) _voices.push_back(std::move(vp));
    }

    std::sort(_voices.begin(), _voices.end(), [](const VoicePreset &a, const VoicePreset &b) {
        if (a.featured != b.featured) return a.featured < b.featured;
        return a.name < b.name;
    });
}

- (NSArray<NSDictionary<NSString *, NSString *> *> *)availableVoices {
    NSString *dir = [VieNeuEngine modelDirectory];
    [self loadVoicesIfNeededFromDir:dir];
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:_voices.size()];
    for (const auto &v : _voices) {
        [arr addObject:@{
            @"id": [NSString stringWithUTF8String:v.name.c_str()] ?: @"",
            @"label": [NSString stringWithUTF8String:v.label.c_str()] ?: @""
        }];
    }
    return arr;
}

- (BOOL)ensureLoadedWithError:(NSString * __autoreleasing *)outErr {
    if (_loaded) return YES;
    if (![self isModelReady]) {
        if (outErr) *outErr = @"Chưa tải gói giọng VieNeu-TTS v3.";
        return NO;
    }

    NSString *dir = [VieNeuEngine modelDirectory];
    [self loadVoicesIfNeededFromDir:dir];

    // 1. Config
    NSData *cfgData = [NSData dataWithContentsOfFile:[dir stringByAppendingPathComponent:@"config.json"]];
    NSDictionary *cfg = cfgData ? [NSJSONSerialization JSONObjectWithData:cfgData options:0 error:nil] : nil;
    if (![cfg isKindOfClass:[NSDictionary class]]) {
        if (outErr) *outErr = @"Lỗi đọc config.json";
        return NO;
    }
    _nVq = [cfg[@"n_vq"] longLongValue];
    _hidden = [cfg[@"hidden_size"] longLongValue];
    _L = [cfg[@"num_hidden_layers"] longLongValue];
    _Lloc = cfg[@"local_num_hidden_layers"] ? [cfg[@"local_num_hidden_layers"] longLongValue] : 1;
    _nHloc = cfg[@"local_num_attention_heads"] ? [cfg[@"local_num_attention_heads"] longLongValue] : 8;
    _hdloc = _hidden / _nHloc;
    _audioPad = [cfg[@"audio_pad_token_id"] longLongValue];
    _tps = [cfg[@"text_prompt_start_token_id"] longLongValue];
    _tpe = [cfg[@"text_prompt_end_token_id"] longLongValue];
    _sgs = [cfg[@"speech_generation_start_token_id"] longLongValue];
    _eosSpeech = [cfg[@"speech_generation_end_token_id"] longLongValue];
    _refSlot = [cfg[@"audio_ref_slot_token_id"] longLongValue];
    _defaultStyleId = cfg[@"default_style_token_id"] ? [cfg[@"default_style_token_id"] longLongValue] : 16;
    _textVocab = [cfg[@"text_vocab_size"] longLongValue];
    _audioVocab = [cfg[@"audio_vocab_size"] longLongValue];
    _spkDim = cfg[@"speaker_embedding_dim"] ? [cfg[@"speaker_embedding_dim"] longLongValue] : 192;

    // 2. sea-g2p
    NSString *dictPath = [dir stringByAppendingPathComponent:@"sea_g2p.bin"];
    _g2p = sea_g2p_open(dictPath.UTF8String);
    if (!_g2p) {
        const char *e = sea_g2p_last_error();
        if (outErr) *outErr = [NSString stringWithFormat:@"sea_g2p_open failed: %s", e ?: "unknown"];
        return NO;
    }

    // 3. Tokenizer
    int64_t unkId = cfg[@"unk_token_id"] ? [cfg[@"unk_token_id"] longLongValue] : 43;
    if (!_tokenizer.loadFromFile([dir stringByAppendingPathComponent:@"tokenizer.json"], unkId)) {
        if (outErr) *outErr = @"Lỗi đọc tokenizer.json";
        return NO;
    }

    // 4. Heads NPZ
    std::unordered_map<std::string, NpyArray> npz;
    if (!loadNpzFile([dir stringByAppendingPathComponent:@"vieneu_v3_heads.npz"].UTF8String, npz)) {
        if (outErr) *outErr = @"Lỗi giải nén vieneu_v3_heads.npz";
        return NO;
    }
    _textEmb = std::move(npz["text_emb"].data);
    _audioEmb = std::move(npz["audio_emb"].data);
    _xvecW = std::move(npz["xvec_w"].data);
    _xvecB = std::move(npz["xvec_b"].data);
    _xvecLnW = std::move(npz["xvec_ln_w"].data);
    _xvecLnB = std::move(npz["xvec_ln_b"].data);
    _xvecLnEps = npz["xvec_ln_eps"].data.empty() ? 1e-5f : npz["xvec_ln_eps"].data[0];

    // 5. ONNX Runtime Sessions (low-spin mobile CPU settings)
    try {
        _ortEnv = std::make_unique<Ort::Env>(ORT_LOGGING_LEVEL_WARNING, "VietSourceVieNeu");
        Ort::SessionOptions so;
        so.SetGraphOptimizationLevel(GraphOptimizationLevel::ORT_ENABLE_ALL);
        so.SetExecutionMode(ExecutionMode::ORT_SEQUENTIAL);
        so.SetInterOpNumThreads(1);
        so.SetIntraOpNumThreads(2);
        so.AddConfigEntry("session.intra_op.allow_spinning", "0");
        so.AddConfigEntry("session.set_denormal_as_zero", "1");

        auto mkSess = [&](NSString *fname) {
            NSString *fp = [dir stringByAppendingPathComponent:fname];
            return std::make_unique<Ort::Session>(*_ortEnv, fp.UTF8String, so);
        };
        _sessPrefill = mkSess(@"vieneu_prefill.onnx");
        _sessDecode = mkSess(@"vieneu_decode_step.onnx");
        _sessAcoustic = mkSess(@"vieneu_acoustic_cached.onnx");
        _sessCodec = mkSess(@"moss_audio_tokenizer_decode_full.onnx");
    } catch (const std::exception &ex) {
        if (outErr) *outErr = [NSString stringWithFormat:@"ORT init error: %s", ex.what()];
        return NO;
    }

    _loaded = YES;
    return YES;
}

- (std::vector<float>)computeAnchor:(const std::vector<float> &)spkEmb {
    int64_t H = _hidden;
    std::vector<float> v = _xvecB;
    cblas_sgemv(CblasRowMajor, CblasNoTrans, (int)H, (int)_spkDim,
                1.0f, _xvecW.data(), (int)_spkDim, spkEmb.data(), 1, 1.0f, v.data(), 1);
    float mean = 0.0f;
    vDSP_meanv(v.data(), 1, &mean, (vDSP_Length)H);
    float negMean = -mean;
    vDSP_vsadd(v.data(), 1, &negMean, v.data(), 1, (vDSP_Length)H);
    float sumSq = 0.0f;
    vDSP_svesq(v.data(), 1, &sumSq, (vDSP_Length)H);
    float invStd = 1.0f / sqrtf(sumSq / (float)H + _xvecLnEps);
    vDSP_vsmul(v.data(), 1, &invStd, v.data(), 1, (vDSP_Length)H);
    vDSP_vma(v.data(), 1, _xvecLnW.data(), 1, _xvecLnB.data(), 1, v.data(), 1, (vDSP_Length)H);
    return v;
}

- (void)embedRow:(const int64_t *)row anchor:(const std::vector<float> &)anchor outPtr:(float *)outPtr {
    int64_t H = _hidden;
    int64_t tId = std::max<int64_t>(0, std::min<int64_t>(_textVocab - 1, row[0]));
    const float *te = &_textEmb[(size_t)tId * (size_t)H];
    for (int64_t i = 0; i < H; i++) outPtr[i] = te[i] + anchor[(size_t)i];

    size_t chStride = (size_t)_audioVocab * (size_t)H;
    for (int64_t ch = 0; ch < _nVq; ch++) {
        int64_t aid = row[1 + ch];
        if (aid != _audioPad && aid >= 0 && aid < _audioVocab) {
            const float *ae = &_audioEmb[(size_t)ch * chStride + (size_t)aid * (size_t)H];
            for (int64_t i = 0; i < H; i++) outPtr[i] += ae[i];
        }
    }
}

- (int64_t)sampleLogits:(const float *)rawLogits vocabSize:(int64_t)V temp:(float)temp topK:(int)topK topP:(float)topP repPen:(float)repPen prev:(const std::vector<int64_t> &)prev {
    std::vector<float> logits(rawLogits, rawLogits + V);
    if (fabsf(repPen - 1.0f) > 1e-4f && !prev.empty()) {
        for (int64_t id : prev) {
            if (id >= 0 && id < V) {
                logits[(size_t)id] = (logits[(size_t)id] < 0.0f) ? (logits[(size_t)id] * repPen) : (logits[(size_t)id] / repPen);
            }
        }
    }
    if (temp <= 0.0f) {
        return (int64_t)(std::max_element(logits.begin(), logits.end()) - logits.begin());
    }
    for (float &x : logits) x /= temp;

    int k = (topK > 0 && topK < V) ? topK : (int)V;
    std::vector<int64_t> idx((size_t)V);
    std::iota(idx.begin(), idx.end(), 0);
    std::partial_sort(idx.begin(), idx.begin() + k, idx.end(), [&](int64_t a, int64_t b) {
        return logits[(size_t)a] > logits[(size_t)b];
    });
    idx.resize((size_t)k);

    float maxL = logits[(size_t)idx[0]];
    std::vector<double> probs((size_t)k);
    double sumP = 0.0;
    for (int i = 0; i < k; i++) {
        probs[(size_t)i] = exp((double)(logits[(size_t)idx[(size_t)i]] - maxL));
        sumP += probs[(size_t)i];
    }
    for (double &p : probs) p /= sumP;

    if (topP > 0.0f && topP < 1.0f) {
        double cum = 0.0;
        size_t keep = 0;
        for (size_t i = 0; i < probs.size(); i++) {
            if (i > 0 && cum >= topP) break;
            cum += probs[i];
            keep++;
        }
        probs.resize(keep);
        idx.resize(keep);
    }

    std::discrete_distribution<size_t> dist(probs.begin(), probs.end());
    return idx[dist(_rng)];
}

- (NSString *)normalizeTextIfReady:(NSString *)text {
    if (text.length == 0) return text;
    std::lock_guard<std::mutex> lk(_engineMutex);
    if (!_g2p) {
        NSString *dictPath = [[VieNeuEngine modelDirectory] stringByAppendingPathComponent:@"sea_g2p.bin"];
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:dictPath error:nil];
        if (!attrs || [attrs fileSize] < 1024) return text;
        _g2p = sea_g2p_open(dictPath.UTF8String);
        if (!_g2p) return text;
    }
    char *norm = sea_g2p_normalize(_g2p, text.UTF8String ?: "", 1);
    if (!norm) return text;
    NSString *res = [NSString stringWithUTF8String:norm] ?: text;
    sea_g2p_string_free(norm);
    return res;
}

- (BOOL)synthesizeText:(NSString *)text
               voiceId:(NSString *)voiceId
            outWavData:(NSData * _Nullable __autoreleasing *)outWav
                 error:(NSString * _Nullable __autoreleasing *)outErr {
    std::lock_guard<std::mutex> lk(_engineMutex);
    if (![self ensureLoadedWithError:outErr]) return NO;
    if (_voices.empty()) {
        if (outErr) *outErr = @"Không tìm thấy giọng đọc preset.";
        return NO;
    }

    const VoicePreset *vp = &_voices[0];
    if (voiceId.length > 0) {
        std::string target = voiceId.UTF8String;
        for (const auto &v : _voices) {
            if (v.name == target) { vp = &v; break; }
        }
    }

    // 1. sea-g2p phonemize
    char *phRaw = sea_g2p_phonemize(_g2p, text.UTF8String ?: "", 1);
    if (!phRaw) {
        const char *e = sea_g2p_last_error();
        if (outErr) *outErr = [NSString stringWithFormat:@"G2P error: %s", e ?: "unknown"];
        return NO;
    }
    NSString *phonemes = [NSString stringWithUTF8String:phRaw] ?: @"";
    sea_g2p_string_free(phRaw);

    // 2. Tokenize phonemes -> build prompt rows (T, 17)
    std::vector<int64_t> phoneIds = _tokenizer.encode(phonemes);
    std::vector<int64_t> textIds;
    textIds.push_back(_defaultStyleId);
    textIds.push_back(_tps);
    textIds.insert(textIds.end(), phoneIds.begin(), phoneIds.end());
    textIds.push_back(_tpe);

    int64_t cols = _nVq + 1;
    int64_t T = (int64_t)textIds.size() + vp->tRef;
    std::vector<int64_t> rows((size_t)T * (size_t)cols, _audioPad);
    for (size_t i = 0; i < textIds.size(); i++) {
        rows[i * (size_t)cols] = textIds[i];
    }
    for (int64_t r = 0; r < vp->tRef; r++) {
        size_t base = (textIds.size() + (size_t)r) * (size_t)cols;
        rows[base] = _refSlot;
        for (int64_t c = 0; c < _nVq; c++) {
            rows[base + 1 + (size_t)c] = vp->refCodes[(size_t)r * (size_t)_nVq + (size_t)c];
        }
    }

    std::vector<float> anchor = [self computeAnchor:vp->speakerEmb];
    std::vector<float> promptEmbeds((size_t)T * (size_t)_hidden);
    for (int64_t r = 0; r < T; r++) {
        [self embedRow:&rows[(size_t)r * (size_t)cols] anchor:anchor outPtr:&promptEmbeds[(size_t)r * (size_t)_hidden]];
    }

    try {
        Ort::MemoryInfo memInfo = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);
        Ort::AllocatorWithDefaultOptions alloc;

        // 3. Prefill
        std::vector<int64_t> preShape = {1, T, _hidden};
        Ort::Value preIn = Ort::Value::CreateTensor<float>(memInfo, promptEmbeds.data(), promptEmbeds.size(), preShape.data(), 3);
        const char *preInNames[] = {"inputs_embeds"};

        size_t numPreOut = _sessPrefill->GetOutputCount();
        std::vector<Ort::AllocatedStringPtr> preOutPtrs;
        std::vector<const char *> preOutNames;
        for (size_t i = 0; i < numPreOut; i++) {
            preOutPtrs.push_back(_sessPrefill->GetOutputNameAllocated(i, alloc));
            preOutNames.push_back(preOutPtrs.back().get());
        }
        auto preOuts = _sessPrefill->Run(Ort::RunOptions{nullptr}, preInNames, &preIn, 1, preOutNames.data(), preOutNames.size());

        // Hidden last token: preOuts[0] shape (1, T, H)
        const float *preHid = preOuts[0].GetTensorData<float>();
        std::vector<float> h((size_t)_hidden);
        memcpy(h.data(), preHid + (size_t)(T - 1) * (size_t)_hidden, (size_t)_hidden * sizeof(float));

        std::vector<Ort::Value> pastK, pastV;
        for (int64_t i = 0; i < _L; i++) pastK.push_back(std::move(preOuts[(size_t)(1 + i)]));
        for (int64_t i = 0; i < _L; i++) pastV.push_back(std::move(preOuts[(size_t)(1 + _L + i)]));

        // Pre-query decoder & acoustic IO names
        std::vector<Ort::AllocatedStringPtr> decInPtrs, decOutPtrs, acInPtrs, acOutPtrs;
        std::vector<const char *> decInNames, decOutNames, acInNames, acOutNames;
        for (size_t i = 0; i < _sessDecode->GetInputCount(); i++) {
            decInPtrs.push_back(_sessDecode->GetInputNameAllocated(i, alloc));
            decInNames.push_back(decInPtrs.back().get());
        }
        for (size_t i = 0; i < _sessDecode->GetOutputCount(); i++) {
            decOutPtrs.push_back(_sessDecode->GetOutputNameAllocated(i, alloc));
            decOutNames.push_back(decOutPtrs.back().get());
        }
        for (size_t i = 0; i < _sessAcoustic->GetInputCount(); i++) {
            acInPtrs.push_back(_sessAcoustic->GetInputNameAllocated(i, alloc));
            acInNames.push_back(acInPtrs.back().get());
        }
        for (size_t i = 0; i < _sessAcoustic->GetOutputCount(); i++) {
            acOutPtrs.push_back(_sessAcoustic->GetOutputNameAllocated(i, alloc));
            acOutNames.push_back(acOutPtrs.back().get());
        }

        int64_t maxNewFrames = std::min<int64_t>(220, 12 + (int64_t)(phonemes.length * 1.6));
        std::vector<std::vector<int64_t>> repHist((size_t)_nVq);
        const size_t repWindow = 16;
        std::vector<int32_t> allCodes;
        allCodes.reserve((size_t)maxNewFrames * (size_t)_nVq);

        std::vector<float> logitsBuf((size_t)std::max(_audioVocab, _textVocab));
        std::vector<float> tok2((size_t)(2 * _hidden));
        std::vector<float> tok1((size_t)_hidden);
        std::vector<float> stepEmb((size_t)_hidden);
        std::vector<int64_t> frameCodes((size_t)_nVq);
        std::vector<int64_t> slotRow((size_t)cols, _audioPad);
        std::vector<int64_t> tok2Shape = {1, 2, _hidden};
        std::vector<int64_t> tok1Shape = {1, 1, _hidden};
        std::vector<int64_t> pos2Shape = {1, 2};
        std::vector<int64_t> pos1Shape = {1, 1};
        std::vector<int64_t> embShape = {1, 1, _hidden};
        std::vector<int64_t> emptyKVShape = {1, _nHloc, 0, _hdloc};
        int64_t pos2[2] = {0, 1};

        for (int64_t step = 0; step < maxNewFrames; step++) {
            // ── Acoustic frame ──
            memcpy(tok2.data(), h.data(), (size_t)_hidden * sizeof(float));
            memcpy(tok2.data() + _hidden, &_textEmb[(size_t)_sgs * (size_t)_hidden], (size_t)_hidden * sizeof(float));

            std::vector<Ort::Value> acIns;
            acIns.reserve((size_t)(2 + 2 * _Lloc));
            acIns.push_back(Ort::Value::CreateTensor<float>(memInfo, tok2.data(), tok2.size(), tok2Shape.data(), 3));
            acIns.push_back(Ort::Value::CreateTensor<int64_t>(memInfo, pos2, 2, pos2Shape.data(), 2));
            for (int64_t i = 0; i < 2 * _Lloc; i++) {
                acIns.push_back(Ort::Value::CreateTensor<float>(memInfo, nullptr, 0, emptyKVShape.data(), 4));
            }
            auto acOut = _sessAcoustic->Run(Ort::RunOptions{nullptr}, acInNames.data(), acIns.data(), acIns.size(), acOutNames.data(), acOutNames.size());

            const float *acHid = acOut[0].GetTensorData<float>(); // (1, 2, H)
            // Check EOS on slot0 via Accelerate BLAS
            cblas_sgemv(CblasRowMajor, CblasNoTrans, (int)_textVocab, (int)_hidden,
                        1.0f, _textEmb.data(), (int)_hidden, acHid, 1, 0.0f, logitsBuf.data(), 1);
            int64_t eosPred = (int64_t)(std::max_element(logitsBuf.begin(), logitsBuf.begin() + _textVocab) - logitsBuf.begin());

            auto sampleCh = [&](int64_t ch, const float *vec) -> int64_t {
                size_t chBase = (size_t)ch * (size_t)_audioVocab * (size_t)_hidden;
                cblas_sgemv(CblasRowMajor, CblasNoTrans, (int)_audioVocab, (int)_hidden,
                            1.0f, _audioEmb.data() + chBase, (int)_hidden, vec, 1, 0.0f, logitsBuf.data(), 1);
                int64_t c = [self sampleLogits:logitsBuf.data() vocabSize:_audioVocab temp:0.8f topK:25 topP:0.95f repPen:1.2f prev:repHist[(size_t)ch]];
                repHist[(size_t)ch].push_back(c);
                if (repHist[(size_t)ch].size() > repWindow) repHist[(size_t)ch].erase(repHist[(size_t)ch].begin());
                return c;
            };

            frameCodes[0] = sampleCh(0, acHid + _hidden);
            std::vector<Ort::Value> acPk, acPv;
            for (int64_t i = 0; i < _Lloc; i++) acPk.push_back(std::move(acOut[(size_t)(1 + i)]));
            for (int64_t i = 0; i < _Lloc; i++) acPv.push_back(std::move(acOut[(size_t)(1 + _Lloc + i)]));

            for (int64_t ch = 1; ch < _nVq; ch++) {
                size_t prevBase = (size_t)(ch - 1) * (size_t)_audioVocab * (size_t)_hidden + (size_t)frameCodes[(size_t)(ch - 1)] * (size_t)_hidden;
                memcpy(tok1.data(), _audioEmb.data() + prevBase, (size_t)_hidden * sizeof(float));
                int64_t pos1 = ch + 1;

                std::vector<Ort::Value> stepIns;
                stepIns.reserve((size_t)(2 + 2 * _Lloc));
                stepIns.push_back(Ort::Value::CreateTensor<float>(memInfo, tok1.data(), tok1.size(), tok1Shape.data(), 3));
                stepIns.push_back(Ort::Value::CreateTensor<int64_t>(memInfo, &pos1, 1, pos1Shape.data(), 2));
                for (int64_t i = 0; i < _Lloc; i++) stepIns.push_back(std::move(acPk[(size_t)i]));
                for (int64_t i = 0; i < _Lloc; i++) stepIns.push_back(std::move(acPv[(size_t)i]));

                auto sOut = _sessAcoustic->Run(Ort::RunOptions{nullptr}, acInNames.data(), stepIns.data(), stepIns.size(), acOutNames.data(), acOutNames.size());
                frameCodes[(size_t)ch] = sampleCh(ch, sOut[0].GetTensorData<float>());
                acPk.clear(); acPv.clear();
                for (int64_t i = 0; i < _Lloc; i++) acPk.push_back(std::move(sOut[(size_t)(1 + i)]));
                for (int64_t i = 0; i < _Lloc; i++) acPv.push_back(std::move(sOut[(size_t)(1 + _Lloc + i)]));
            }

            for (int64_t c : frameCodes) allCodes.push_back((int32_t)c);
            if (eosPred == _eosSpeech) break;

            // ── Backbone decode step ──
            std::fill(slotRow.begin(), slotRow.end(), _audioPad);
            slotRow[0] = _sgs;
            for (int64_t c = 0; c < _nVq; c++) slotRow[1 + (size_t)c] = frameCodes[(size_t)c];
            [self embedRow:slotRow.data() anchor:anchor outPtr:stepEmb.data()];

            int64_t decPos = T + step;
            std::vector<Ort::Value> decIns;
            decIns.reserve((size_t)(2 + 2 * _L));
            decIns.push_back(Ort::Value::CreateTensor<float>(memInfo, stepEmb.data(), stepEmb.size(), embShape.data(), 3));
            decIns.push_back(Ort::Value::CreateTensor<int64_t>(memInfo, &decPos, 1, pos1Shape.data(), 2));
            for (int64_t i = 0; i < _L; i++) decIns.push_back(std::move(pastK[(size_t)i]));
            for (int64_t i = 0; i < _L; i++) decIns.push_back(std::move(pastV[(size_t)i]));

            auto decOuts = _sessDecode->Run(Ort::RunOptions{nullptr}, decInNames.data(), decIns.data(), decIns.size(), decOutNames.data(), decOutNames.size());
            memcpy(h.data(), decOuts[0].GetTensorData<float>(), (size_t)_hidden * sizeof(float));
            pastK.clear(); pastV.clear();
            for (int64_t i = 0; i < _L; i++) pastK.push_back(std::move(decOuts[(size_t)(1 + i)]));
            for (int64_t i = 0; i < _L; i++) pastV.push_back(std::move(decOuts[(size_t)(1 + _L + i)]));
        }

        if (allCodes.empty()) {
            if (outErr) *outErr = @"Không sinh được frame âm thanh.";
            return NO;
        }

        // 4. MOSS-Nano Codec Decode
        int64_t nFrames = (int64_t)(allCodes.size() / (size_t)_nVq);
        std::vector<int64_t> codeShape = {1, nFrames, _nVq};
        int32_t codeLen = (int32_t)nFrames;
        std::vector<int64_t> lenShape = {1};
        const char *cInNames[] = {"audio_codes", "audio_code_lengths"};
        Ort::AllocatedStringPtr cOut0 = _sessCodec->GetOutputNameAllocated(0, alloc);
        const char *cOutNames[] = {cOut0.get()};
        std::vector<Ort::Value> cIns;
        cIns.push_back(Ort::Value::CreateTensor<int32_t>(memInfo, allCodes.data(), allCodes.size(), codeShape.data(), 3));
        cIns.push_back(Ort::Value::CreateTensor<int32_t>(memInfo, &codeLen, 1, lenShape.data(), 1));
        auto cOut = _sessCodec->Run(Ort::RunOptions{nullptr}, cInNames, cIns.data(), 2, cOutNames, 1);

        auto info = cOut[0].GetTensorTypeAndShapeInfo();
        std::vector<int64_t> wShape = info.GetShape();
        const float *wRaw = cOut[0].GetTensorData<float>();
        size_t nSamples = (wShape.size() >= 3) ? (size_t)wShape[2] : (size_t)info.GetElementCount();
        int64_t nCh = (wShape.size() >= 3) ? wShape[1] : 1;

        std::vector<float> mono(nSamples);
        if (nCh >= 2) {
            for (size_t i = 0; i < nSamples; i++) {
                float sum = 0.0f;
                for (int64_t ch = 0; ch < nCh; ch++) sum += wRaw[(size_t)ch * nSamples + i];
                mono[i] = sum / (float)nCh;
            }
        } else {
            memcpy(mono.data(), wRaw, nSamples * sizeof(float));
        }

        if (outWav) *outWav = pcmFloatToWavData(mono.data(), nSamples, 48000);
        return YES;
    } catch (const std::exception &ex) {
        if (outErr) *outErr = [NSString stringWithFormat:@"Synthesis error: %s", ex.what()];
        return NO;
    }
}

@end
