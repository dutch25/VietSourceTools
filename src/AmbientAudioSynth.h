#ifndef AMBIENT_AUDIO_SYNTH_H
#define AMBIENT_AUDIO_SYNTH_H

#import <Foundation/Foundation.h>
#include <math.h>
#include <stdlib.h>

static inline float vs_randf(uint32_t *seed) {
    *seed = (*seed) * 1664525u + 1013904223u;
    return ((float)((*seed) >> 16) / 32768.0f) - 1.0f;
}

static inline void vs_add_rain_layer(float *buf, uint32_t total, uint32_t sr, uint32_t *seed, float cutoff, float gain, int drops) {
    float b0 = 0, b1 = 0, b2 = 0, lp1 = 0, lp2 = 0;
    for (uint32_t i = 0; i < total; i++) {
        float w = vs_randf(seed);
        b0 = 0.998f * b0 + w * 0.018f;
        b1 = 0.988f * b1 + w * 0.022f;
        b2 = 0.960f * b2 + w * 0.030f;
        float pink = (b0 + b1 + b2) * 0.35f;
        lp1 = lp1 + cutoff * (pink - lp1);
        lp2 = lp2 + cutoff * (lp1 - lp2);
        buf[i] += lp2 * gain;
    }
    uint32_t loopLen = total - (sr / 2);
    for (int d = 0; d < drops; d++) {
        vs_randf(seed);
        uint32_t start = ((*seed) >> 8) % (loopLen - 2500);
        vs_randf(seed);
        float freq = 440.0f + (float)(((*seed) >> 16) % 720);
        float amp = (0.028f + 0.022f * (((*seed) >> 8 & 0xFF) / 255.0f)) * (gain / 0.45f);
        uint32_t dur = (uint32_t)(0.16f * sr);
        for (uint32_t k = 0; k < dur && (start + k) < total; k++) {
            float t = (float)k / (float)sr;
            float env = sinf(fminf(1.0f, t / 0.008f) * (float)M_PI_2) * expf(-t * 26.0f);
            buf[start + k] += amp * env * sinf(2.0f * (float)M_PI * freq * t);
        }
    }
}

static inline void vs_add_chords(float *buf, uint32_t total, uint32_t sr, uint32_t fade,
                                 const float chords[4][4], float decay, float amp, float harmonic2) {
    uint32_t chordSamples = (total - fade) / 4;
    for (int c = 0; c < 4; c++) {
        uint32_t start = (uint32_t)c * chordSamples;
        for (uint32_t k = 0; k < chordSamples + fade && (start + k) < total; k++) {
            float t = (float)k / (float)sr;
            float env = sinf(fminf(1.0f, t / 0.03f) * (float)M_PI_2) * expf(-t * decay);
            float s = 0.0f;
            for (int n = 0; n < 4; n++) {
                float f = chords[c][n];
                s += amp * sinf(2.0f * (float)M_PI * f * t)
                   + harmonic2 * expf(-t * (decay * 2.5f)) * sinf(4.0f * (float)M_PI * f * t);
            }
            buf[start + k] += s * env;
        }
    }
}

static inline void vs_add_pad(float *buf, uint32_t total, uint32_t sr, const float freqs[5], float amp, float lfoBase) {
    for (uint32_t i = 0; i < total; i++) {
        float t = (float)i / (float)sr;
        float s = 0.0f;
        for (int p = 0; p < 5; p++) {
            float lfo = 0.55f + 0.45f * sinf(2.0f * (float)M_PI * (lfoBase + p * 0.025f) * t + p);
            s += lfo * amp * sinf(2.0f * (float)M_PI * freqs[p] * t);
        }
        buf[i] += s;
    }
}

static inline void vs_add_plucks(float *buf, uint32_t total, uint32_t sr, const float *notes, int noteCount,
                                 int count, float interval, float amp, float decay, float attack) {
    for (int c = 0; c < count; c++) {
        uint32_t start = (uint32_t)(((float)c * interval + 0.35f) * sr);
        float f = notes[c % noteCount];
        uint32_t dur = (uint32_t)(2.4f * sr);
        for (uint32_t k = 0; k < dur && (start + k) < total; k++) {
            float t = (float)k / (float)sr;
            float env = sinf(fminf(1.0f, t / attack) * (float)M_PI_2) * expf(-t * decay);
            buf[start + k] += amp * env * sinf(2.0f * (float)M_PI * f * t);
        }
    }
}

static inline NSData *vs_generate_ambient_wav(NSInteger theme) {
    uint32_t sr = 22050;
    uint32_t seconds = (theme >= 10 || theme == 4) ? 12 : 6;
    uint32_t numSamples = sr * seconds;
    uint32_t fade = sr / 2;
    uint32_t total = numSamples + fade;
    float *buf = (float *)calloc(total, sizeof(float));
    if (!buf) return nil;

    uint32_t seed = 987654321u + (uint32_t)theme * 1337u;

    switch (theme) {
        case 1: // Mưa Anime
            vs_add_rain_layer(buf, total, sr, &seed, 0.14f, 0.45f, 28);
            break;
        case 2: { // Mưa Rào Xa (Mái tôn êm)
            vs_add_rain_layer(buf, total, sr, &seed, 0.10f, 0.58f, 12);
            for (uint32_t i = 0; i < total; i++) {
                float t = (float)i / (float)sr;
                buf[i] += 0.04f * (0.5f + 0.5f * sinf(2.0f * (float)M_PI * (t / 3.0f))) * sinf(2.0f * (float)M_PI * 58.0f * t);
            }
            break;
        }
        case 3: // Mưa Rơi Lá Tre
            vs_add_rain_layer(buf, total, sr, &seed, 0.20f, 0.35f, 45);
            break;
        case 4: { // Sóng Biển Đêm
            float b0 = 0, b1 = 0, lp = 0;
            for (uint32_t i = 0; i < total; i++) {
                float w = vs_randf(&seed);
                b0 = 0.996f * b0 + w * 0.022f;
                b1 = 0.980f * b1 + w * 0.030f;
                lp = lp + 0.12f * ((b0 + b1) * 0.4f - lp);
                float t = (float)i / (float)sr;
                float wave = 0.25f + 0.75f * powf(0.5f - 0.5f * cosf(2.0f * (float)M_PI * (t / 6.0f)), 1.6f);
                buf[i] = lp * wave * 0.65f;
            }
            break;
        }
        case 5: // Suối Chảy Róc Rách
            vs_add_rain_layer(buf, total, sr, &seed, 0.24f, 0.30f, 65);
            break;
        case 6: { // Lò Sưởi Ấm
            float b0 = 0, lp = 0;
            for (uint32_t i = 0; i < total; i++) {
                float w = vs_randf(&seed);
                b0 = 0.997f * b0 + w * 0.020f;
                lp = lp + 0.08f * (b0 - lp);
                buf[i] = lp * 0.55f;
            }
            for (int p = 0; p < 24; p++) {
                vs_randf(&seed);
                uint32_t start = (seed >> 8) % (numSamples - 800);
                float amp = 0.08f + 0.09f * (((seed >> 16) & 0xFF) / 255.0f);
                for (uint32_t k = 0; k < 220 && (start + k) < total; k++) {
                    float t = (float)k / (float)sr;
                    buf[start + k] += amp * expf(-t * 140.0f) * vs_randf(&seed);
                }
            }
            break;
        }
        case 7: { // Rừng Đêm (Gió & Dế)
            vs_add_rain_layer(buf, total, sr, &seed, 0.07f, 0.30f, 0);
            for (int c = 0; c < 8; c++) {
                uint32_t start = (uint32_t)(((float)c * 0.72f + 0.1f) * sr);
                for (int pulse = 0; pulse < 3; pulse++) {
                    uint32_t ps = start + pulse * (uint32_t)(0.055f * sr);
                    for (uint32_t k = 0; k < (uint32_t)(0.035f * sr) && (ps + k) < total; k++) {
                        float t = (float)k / (float)sr;
                        buf[ps + k] += 0.018f * sinf(t / 0.035f * (float)M_PI) * sinf(2.0f * (float)M_PI * 4100.0f * t);
                    }
                }
            }
            break;
        }
        case 8: { // Gió Núi Mùa Thu
            float b0 = 0, lp = 0;
            for (uint32_t i = 0; i < total; i++) {
                float w = vs_randf(&seed);
                b0 = 0.996f * b0 + w * 0.025f;
                float t = (float)i / (float)sr;
                float mod = 0.04f + 0.12f * (0.5f + 0.5f * sinf(2.0f * (float)M_PI * (t / 3.0f)));
                lp = lp + mod * (b0 - lp);
                buf[i] = lp * 0.55f;
            }
            break;
        }
        case 9: { // Tiếng Ồn Nâu (Brown Noise Ngủ Sâu)
            float brown = 0;
            for (uint32_t i = 0; i < total; i++) {
                brown = (brown + 0.02f * vs_randf(&seed)) / 1.02f;
                buf[i] = brown * 0.75f;
            }
            break;
        }
        case 10: { // Piano Đêm Khuya (Slow Rhodes)
            const float ch[4][4] = {
                {174.61f, 220.00f, 261.63f, 329.63f},
                {164.81f, 196.00f, 246.94f, 293.66f},
                {146.83f, 174.61f, 220.00f, 261.63f},
                {130.81f, 164.81f, 196.00f, 246.94f},
            };
            vs_add_chords(buf, total, sr, fade, ch, 0.95f, 0.075f, 0.018f);
            break;
        }
        case 11: { // Lo-fi Quán Đêm (Warm Vinyl)
            const float ch[4][4] = {
                {164.81f, 196.00f, 246.94f, 293.66f},
                {146.83f, 174.61f, 220.00f, 261.63f},
                {130.81f, 164.81f, 196.00f, 246.94f},
                {146.83f, 174.61f, 220.00f, 293.66f},
            };
            vs_add_chords(buf, total, sr, fade, ch, 1.15f, 0.068f, 0.015f);
            for (int p = 0; p < 30; p++) {
                vs_randf(&seed);
                uint32_t st = (seed >> 8) % (numSamples - 200);
                for (uint32_t k = 0; k < 60 && (st + k) < total; k++) {
                    buf[st + k] += 0.018f * expf(-((float)k / sr) * 180.0f) * vs_randf(&seed);
                }
            }
            break;
        }
        case 12: { // Thành Phố Mưa Đêm (Lo-fi + Rain)
            const float ch[4][4] = {
                {174.61f, 220.00f, 261.63f, 329.63f},
                {164.81f, 196.00f, 246.94f, 293.66f},
                {146.83f, 174.61f, 220.00f, 261.63f},
                {130.81f, 164.81f, 196.00f, 246.94f},
            };
            vs_add_rain_layer(buf, total, sr, &seed, 0.13f, 0.28f, 14);
            vs_add_chords(buf, total, sr, fade, ch, 1.0f, 0.062f, 0.014f);
            break;
        }
        case 13: { // Vũ Trụ Tĩnh Lặng (Space Drone)
            const float f[5] = {65.41f, 98.00f, 130.81f, 196.00f, 261.63f};
            vs_add_pad(buf, total, sr, f, 0.055f, 0.04f);
            break;
        }
        case 14: { // Sao Băng (Music Box Mơ Màng)
            const float f[5] = {130.81f, 196.00f, 261.63f, 329.63f, 392.00f};
            const float mb[8] = {523.25f, 659.25f, 783.99f, 659.25f, 587.33f, 523.25f, 440.00f, 523.25f};
            vs_add_pad(buf, total, sr, f, 0.032f, 0.06f);
            vs_add_plucks(buf, total, sr, mb, 8, 12, 0.95f, 0.045f, 3.2f, 0.005f);
            break;
        }
        case 15: { // Ru Ngủ 432Hz (Delta Calm)
            const float f[5] = {108.00f, 162.00f, 216.00f, 324.00f, 432.00f};
            vs_add_pad(buf, total, sr, f, 0.050f, 0.05f);
            break;
        }
        case 16: { // Binaural Thư Giãn (Alpha 10Hz)
            for (uint32_t i = 0; i < total; i++) {
                float t = (float)i / (float)sr;
                buf[i] = 0.075f * sinf(2.0f * (float)M_PI * 180.0f * t)
                       + 0.075f * sinf(2.0f * (float)M_PI * 190.0f * t)
                       + 0.035f * sinf(2.0f * (float)M_PI * 90.0f * t);
            }
            break;
        }
        case 17: { // Xuân Nhật Anime (Warm Acoustic)
            const float ch[4][4] = {
                {130.81f, 164.81f, 196.00f, 246.94f}, // Cmaj7
                {196.00f, 246.94f, 293.66f, 369.99f}, // Gmaj7
                {174.61f, 220.00f, 261.63f, 329.63f}, // Fmaj7
                {164.81f, 196.00f, 246.94f, 293.66f}, // Em7
            };
            vs_add_chords(buf, total, sr, fade, ch, 0.90f, 0.068f, 0.016f);
            break;
        }
        case 18: { // Thu Vàng Hoài Niệm (Nostalgic Pad)
            const float ch[4][4] = {
                {110.00f, 164.81f, 220.00f, 246.94f}, // Am9
                {174.61f, 220.00f, 261.63f, 329.63f}, // Fmaj7
                {146.83f, 174.61f, 220.00f, 261.63f}, // Dm7
                {164.81f, 220.00f, 246.94f, 329.63f}, // E7sus4
            };
            vs_add_chords(buf, total, sr, fade, ch, 0.85f, 0.070f, 0.014f);
            break;
        }
        default: { // 19: Đêm Đông Tuyết Rơi (Crystal Pad)
            const float f[5] = {130.81f, 196.00f, 261.63f, 523.25f, 783.99f};
            vs_add_pad(buf, total, sr, f, 0.045f, 0.06f);
            break;
        }
    }

    // Seamless 0.5s crossfade
    for (uint32_t i = 0; i < fade; i++) {
        float w = (float)i / (float)fade;
        buf[i] = buf[i] * w + buf[numSamples + i] * (1.0f - w);
    }

    uint32_t dataSize = numSamples * 2;
    NSMutableData *wav = [NSMutableData dataWithCapacity:(44 + dataSize)];
    uint32_t chunkSize = 36 + dataSize;
    uint16_t audioFmt = 1, numCh = 1, bits = 16;
    uint32_t byteRate = sr * 2;
    uint16_t blockAlign = 2;
    uint32_t sub1 = 16;

    [wav appendBytes:"RIFF" length:4]; [wav appendBytes:&chunkSize length:4];
    [wav appendBytes:"WAVEfmt " length:8]; [wav appendBytes:&sub1 length:4];
    [wav appendBytes:&audioFmt length:2]; [wav appendBytes:&numCh length:2];
    [wav appendBytes:&sr length:4]; [wav appendBytes:&byteRate length:4];
    [wav appendBytes:&blockAlign length:2]; [wav appendBytes:&bits length:2];
    [wav appendBytes:"data" length:4]; [wav appendBytes:&dataSize length:4];

    for (uint32_t i = 0; i < numSamples; i++) {
        int16_t pcm = (int16_t)fmaxf(-32767.0f, fminf(32767.0f, buf[i] * 32767.0f));
        [wav appendBytes:&pcm length:2];
    }
    free(buf);
    return wav;
}

#endif
