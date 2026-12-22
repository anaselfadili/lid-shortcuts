// Small C layer over the lid sensor, Core Audio and the media keys service.
#pragma once
#include <stdbool.h>
#include <sys/types.h>

/// Lid angle in degrees (0 shut, about 90 upright), or -1 if it can't be read.
int lid_angle(void);

typedef enum { MIC_FAILED = 0, MIC_MUTED = 1, MIC_ALREADY_MUTED = 2 } MicResult;
/// Mutes the default microphone. `uid` and `volume` are what mic_restore needs to undo it.
MicResult mic_mute(char *uid, int uid_size, float *volume);
/// Undoes mic_mute. False if that microphone is gone or refused.
bool mic_restore(const char *uid, float volume);
/// 1 muted, 0 live, -1 unknown. For the default microphone.
int mic_is_muted(void);

/// Processes playing sound now, leaving out calls (they also use a microphone) and system alert sounds.
int playing_processes(pid_t *out, int max);
/// Asks whatever owns the media keys to pause or play. Pausing when nothing plays does nothing.
bool media_pause(void);
bool media_play(void);
