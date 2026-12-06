#import "SGDSPEffects.h"
#import <math.h>
#import <stdlib.h>
#import <string.h>

#pragma mark - bass boost

static const double kShelfFrequency = 100, kDetectorFrequency = 150, kKneeDB = -3;
// Up to here the lift is held under the knee and stays clean. Past it the lift is given whatever the level,
// twice a decibel for each one asked, and what goes over full scale is bent into saturation.
static const double kCleanDB = 15;
enum { kBassStep = 32 };   // frames between the shelf's redesigns

struct SGDSPBass {
    double rate, maxGain, forced, gain;
    double level, levelAttack, levelRelease, gainAttack, gainRelease;
    SGBiquad detector, shelf;
    SGBiquadState detectorState, shelfState[2];
};

SGDSPBass *SGDSPBassCreate(double rate, double maxGainDB) {
    SGDSPBass *bass = calloc(1, sizeof *bass);
    if (!bass) return NULL;
    bass->rate = rate;
    bass->detector = SGBiquadLowPass(rate, kDetectorFrequency, M_SQRT1_2);
    bass->levelAttack = exp(-1 / (0.005 * rate));
    bass->levelRelease = exp(-1 / (0.2 * rate));
    bass->gainAttack = exp(-kBassStep / (0.01 * rate));
    bass->gainRelease = exp(-kBassStep / (0.3 * rate));
    SGDSPBassSet(bass, maxGainDB);
    bass->gain = bass->maxGain;
    bass->shelf = SGBiquadLowShelf(rate, kShelfFrequency, M_SQRT1_2, bass->gain);
    return bass;
}

void SGDSPBassSet(SGDSPBass *bass, double maxGainDB) {
    bass->maxGain = fmax(0, maxGainDB);
    bass->forced = bass->maxGain > kCleanDB ? fmin(bass->maxGain, 2 * (bass->maxGain - kCleanDB)) : 0;
}

void SGDSPBassRun(void *state, float *left, float *right, uint32_t frames) {
    SGDSPBass *bass = state;
    for (uint32_t start = 0; start < frames; start += kBassStep) {
        uint32_t end = start + kBassStep < frames ? start + kBassStep : frames;
        for (uint32_t i = start; i < end; i++) {
            double low = fabs(SGBiquadTick(&bass->detector, &bass->detectorState, 0.5 * (left[i] + right[i])));
            double coefficient = low > bass->level ? bass->levelAttack : bass->levelRelease;
            bass->level = low + (bass->level - low) * coefficient;
        }
        // As much lift as keeps the lows' peaks under the knee, and no more than asked for.
        double levelDB = 20 * log10(bass->level + 1e-9);
        double target = fmax(bass->forced, fmin(bass->maxGain, kKneeDB - levelDB));
        double coefficient = target < bass->gain ? bass->gainAttack : bass->gainRelease;
        double gain = target + (bass->gain - target) * coefficient;
        if (fabs(gain - bass->gain) > 0.005) {
            bass->gain = gain;
            bass->shelf = SGBiquadLowShelf(bass->rate, kShelfFrequency, M_SQRT1_2, gain);
        }
        SGBiquadRun(&bass->shelf, &bass->shelfState[0], 1, left + start, end - start);
        SGBiquadRun(&bass->shelf, &bass->shelfState[1], 1, right + start, end - start);
        if (bass->forced <= 0) continue;
        for (uint32_t i = start; i < end; i++) {
            left[i] = tanhf(left[i]);
            right[i] = tanhf(right[i]);
        }
    }
}

#pragma mark - the equalizer

struct SGDSPEqualizer {
    SGBiquad bands[15];
    SGBiquadState states[2][15];
};

SGDSPEqualizer *SGDSPEqualizerCreate(const SGBiquad bands[15]) {
    SGDSPEqualizer *equalizer = calloc(1, sizeof *equalizer);
    if (equalizer) SGDSPEqualizerSet(equalizer, bands);
    return equalizer;
}

void SGDSPEqualizerSet(SGDSPEqualizer *equalizer, const SGBiquad bands[15]) {
    memcpy(equalizer->bands, bands, sizeof equalizer->bands);
}

void SGDSPEqualizerRun(void *state, float *left, float *right, uint32_t frames) {
    SGDSPEqualizer *equalizer = state;
    SGBiquadRun(equalizer->bands, equalizer->states[0], 15, left, frames);
    SGBiquadRun(equalizer->bands, equalizer->states[1], 15, right, frames);
}

#pragma mark - ViPER DDC

struct SGDSPCascade {
    SGBiquad *sections;
    SGBiquadState *states[2];
    int count;
};

SGDSPCascade *SGDSPCascadeCreate(SGBiquad *sections, int count) {
    SGDSPCascade *cascade = calloc(1, sizeof *cascade);
    if (!cascade) {
        free(sections);
        return NULL;
    }
    cascade->sections = sections;
    cascade->count = count;
    cascade->states[0] = calloc(count ? count : 1, sizeof(SGBiquadState));
    cascade->states[1] = calloc(count ? count : 1, sizeof(SGBiquadState));
    if (!cascade->states[0] || !cascade->states[1]) {
        SGDSPCascadeFree(cascade);
        return NULL;
    }
    return cascade;
}

void SGDSPCascadeRun(void *state, float *left, float *right, uint32_t frames) {
    SGDSPCascade *cascade = state;
    SGBiquadRun(cascade->sections, cascade->states[0], cascade->count, left, frames);
    SGBiquadRun(cascade->sections, cascade->states[1], cascade->count, right, frames);
}

void SGDSPCascadeFree(void *state) {
    SGDSPCascade *cascade = state;
    if (!cascade) return;
    free(cascade->sections);
    free(cascade->states[0]);
    free(cascade->states[1]);
    free(cascade);
}

#pragma mark - stereo widening

struct SGDSPWide {
    double side;
    SGBiquad highs;
    SGBiquadState highsState;
};

SGDSPWide *SGDSPWideCreate(double rate, double levelPercent) {
    SGDSPWide *wide = calloc(1, sizeof *wide);
    if (!wide) return NULL;
    wide->highs = SGBiquadHighPass(rate, 150, M_SQRT1_2);
    SGDSPWideSet(wide, levelPercent);
    return wide;
}

void SGDSPWideSet(SGDSPWide *wide, double levelPercent) {
    wide->side = fmax(0, levelPercent) / 50;
}

void SGDSPWideRun(void *state, float *left, float *right, uint32_t frames) {
    SGDSPWide *wide = state;
    double extra = wide->side - 1;
    for (uint32_t i = 0; i < frames; i++) {
        double mid = 0.5 * ((double)left[i] + right[i]), side = 0.5 * ((double)left[i] - right[i]);
        // Narrowing scales the whole side; widening adds to it over 150 Hz only, so the bass stays centred.
        double highs = SGBiquadTick(&wide->highs, &wide->highsState, side);
        side = extra > 0 ? side + extra * highs : side * wide->side;
        left[i] = (float)(mid + side);
        right[i] = (float)(mid - side);
    }
}

#pragma mark - round the head

enum { kOrbitLine = 128 };   // samples kept for each ear: the far ear's lag is well under a millisecond
static const double kOrbitLag = 0.00062;   // seconds the far ear is behind with the sound hard to one side

struct SGDSPOrbit {
    double rate, phase, step, depth;
    float line[2][kOrbitLine];
    uint32_t at;
    float shade[2];
};

SGDSPOrbit *SGDSPOrbitCreate(double rate, double seconds, double depthPercent) {
    SGDSPOrbit *orbit = calloc(1, sizeof *orbit);
    if (!orbit) return NULL;
    orbit->rate = rate > 0 ? rate : 48000;
    SGDSPOrbitSet(orbit, seconds, depthPercent);
    return orbit;
}

void SGDSPOrbitSet(SGDSPOrbit *orbit, double seconds, double depthPercent) {
    orbit->step = 1 / (fmax(1, seconds) * orbit->rate);
    orbit->depth = fmax(0, fmin(100, depthPercent)) / 100;
}

// The sample `back` samples ago, between the two it falls between.
static float orbitTap(const float *line, uint32_t at, float back) {
    uint32_t whole = (uint32_t)back;
    float part = back - (float)whole;
    float near = line[(at - whole) & (kOrbitLine - 1)], far = line[(at - whole - 1) & (kOrbitLine - 1)];
    return near + (far - near) * part;
}

void SGDSPOrbitRun(void *state, float *left, float *right, uint32_t frames) {
    SGDSPOrbit *orbit = state;
    float depth = (float)orbit->depth, mostLag = (float)fmin(kOrbitLine - 2, kOrbitLag * orbit->rate);
    for (uint32_t i = 0; i < frames; i++) {
        float angle = (float)(orbit->phase * 2 * M_PI);
        orbit->phase += orbit->step;
        if (orbit->phase >= 1) orbit->phase -= 1;
        // side: -1 hard left ... 1 hard right. front: 1 ahead ... -1 behind.
        float side = sinf(angle), front = cosf(angle);
        float mid = 0.5f * (left[i] + right[i]), wide = 0.5f * (left[i] - right[i]);
        float pan = (side + 1) * (float)M_PI_4;
        // Level across the turn: a little over the mix hard to one side, a little under in the middle.
        float l = mid * cosf(pan) * 1.2f + wide * 0.5f, r = mid * sinf(pan) * 1.2f - wide * 0.5f;
        uint32_t at = orbit->at = (orbit->at + 1) & (kOrbitLine - 1);
        orbit->line[0][at] = l;
        orbit->line[1][at] = r;
        float away = fabsf(side), lag = away * mostLag;
        // The ear the sound is away from: later, and with its highs taken down by the head between.
        int farEar = side > 0 ? 0 : 1;
        float heard[2] = {l, r};
        heard[farEar] = orbitTap(orbit->line[farEar], at, lag);
        float behind = front < 0 ? -front : 0;
        for (int ear = 0; ear < 2; ear++) {
            float open = 1 - (ear == farEar ? 0.7f * away : 0) - 0.35f * behind;
            orbit->shade[ear] += open * (heard[ear] - orbit->shade[ear]);
            heard[ear] = orbit->shade[ear] * (1 - 0.12f * behind);
        }
        left[i] += depth * (heard[0] - left[i]);
        right[i] += depth * (heard[1] - right[i]);
    }
}
