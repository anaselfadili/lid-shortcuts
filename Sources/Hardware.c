#include "Hardware.h"
#include <CoreAudio/CoreAudio.h>
#include <IOKit/hid/IOHIDLib.h>
#include <dlfcn.h>
#include <string.h>

// MARK: Lid

static IOHIDDeviceRef find_lid(void) {
    int page = 0x20, usage = 0x8A;                        // Sensor page, hinge angle
    CFNumberRef p = CFNumberCreate(NULL, kCFNumberIntType, &page), u = CFNumberCreate(NULL, kCFNumberIntType, &usage);
    const void *keys[] = {CFSTR(kIOHIDPrimaryUsagePageKey), CFSTR(kIOHIDPrimaryUsageKey)}, *values[] = {p, u};
    CFDictionaryRef match = CFDictionaryCreate(NULL, keys, values, 2, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    static IOHIDManagerRef manager;                       // keeps the device alive
    if (manager) CFRelease(manager);
    manager = IOHIDManagerCreate(NULL, kIOHIDOptionsTypeNone);
    IOHIDManagerSetDeviceMatching(manager, match);
    CFSetRef set = IOHIDManagerCopyDevices(manager);
    IOHIDDeviceRef found = NULL;
    CFIndex n = set ? CFSetGetCount(set) : 0;
    if (n > 0 && n < 16) {
        const void *all[16];
        CFSetGetValues(set, all);
        if (IOHIDDeviceOpen((IOHIDDeviceRef)all[0], kIOHIDOptionsTypeNone) == kIOReturnSuccess)
            found = (IOHIDDeviceRef)CFRetain(all[0]);
    }
    if (set) CFRelease(set);
    CFRelease(match); CFRelease(p); CFRelease(u);
    return found;
}

int lid_angle(void) {
    static IOHIDDeviceRef device;
    static int wait;
    if (!device) {
        if (wait > 0) { wait--; return -1; }              // look again only now and then
        device = find_lid();
        if (!device) { wait = 20; return -1; }
    }
    uint8_t r[8] = {0};
    CFIndex size = sizeof r;
    if (IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, 1, r, &size) != kIOReturnSuccess || size < 3) {
        IOHIDDeviceClose(device, kIOHIDOptionsTypeNone);
        CFRelease(device);
        device = NULL;
        return -1;
    }
    int angle = r[2] << 8 | r[1];
    return angle <= 360 ? angle : -1;
}

// MARK: Audio

static AudioObjectPropertyAddress at(AudioObjectPropertySelector s, AudioObjectPropertyScope scope) {
    return (AudioObjectPropertyAddress){s, scope, kAudioObjectPropertyElementMain};
}
static bool get(AudioObjectID o, AudioObjectPropertySelector s, AudioObjectPropertyScope scope, void *v, UInt32 size) {
    AudioObjectPropertyAddress a = at(s, scope);
    return AudioObjectHasProperty(o, &a) && AudioObjectGetPropertyData(o, &a, 0, NULL, &size, v) == noErr;
}
static bool put(AudioObjectID o, AudioObjectPropertySelector s, AudioObjectPropertyScope scope, const void *v, UInt32 size) {
    AudioObjectPropertyAddress a = at(s, scope);
    Boolean ok = false;
    return AudioObjectHasProperty(o, &a) && AudioObjectIsPropertySettable(o, &a, &ok) == noErr && ok
        && AudioObjectSetPropertyData(o, &a, 0, NULL, size, v) == noErr;
}
static bool get_string(AudioObjectID o, AudioObjectPropertySelector s, char *out, int size) {
    CFStringRef v = NULL;
    if (!get(o, s, kAudioObjectPropertyScopeGlobal, &v, sizeof v) || !v) return false;
    bool ok = CFStringGetCString(v, out, size, kCFStringEncodingUTF8);
    CFRelease(v);
    return ok;
}
static AudioObjectID default_mic(void) {
    AudioObjectID d = kAudioObjectUnknown;
    get(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultInputDevice, kAudioObjectPropertyScopeGlobal, &d, sizeof d);
    return d;
}
#define IN kAudioObjectPropertyScopeInput

int mic_is_muted(void) {
    AudioObjectID d = default_mic();
    UInt32 muted = 0;
    float volume = 1;
    if (!d) return -1;
    if (get(d, kAudioDevicePropertyMute, IN, &muted, sizeof muted)) return muted != 0;
    return get(d, kAudioDevicePropertyVolumeScalar, IN, &volume, sizeof volume) ? volume == 0 : -1;
}

MicResult mic_mute(char *uid, int uid_size, float *volume) {
    AudioObjectID d = default_mic();
    *volume = -1;                                         // -1: the mute switch was used, not the volume
    if (!d || !get_string(d, kAudioDevicePropertyDeviceUID, uid, uid_size)) return MIC_FAILED;
    if (mic_is_muted() == 1) return MIC_ALREADY_MUTED;
    UInt32 on = 1;
    if (put(d, kAudioDevicePropertyMute, IN, &on, sizeof on)) return MIC_MUTED;
    float zero = 0;
    if (get(d, kAudioDevicePropertyVolumeScalar, IN, volume, sizeof *volume)
        && put(d, kAudioDevicePropertyVolumeScalar, IN, &zero, sizeof zero)) return MIC_MUTED;
    return MIC_FAILED;
}

bool mic_restore(const char *uid, float volume) {
    AudioObjectID list[128];
    UInt32 size = sizeof list, off = 0;
    AudioObjectPropertyAddress a = at(kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, NULL, &size, list) != noErr) return false;
    for (UInt32 i = 0; i < size / sizeof *list; i++) {
        char name[256];
        if (!get_string(list[i], kAudioDevicePropertyDeviceUID, name, sizeof name) || strcmp(name, uid)) continue;
        return volume < 0 ? put(list[i], kAudioDevicePropertyMute, IN, &off, sizeof off)
                          : put(list[i], kAudioDevicePropertyVolumeScalar, IN, &volume, sizeof volume);
    }
    return false;
}

int playing_processes(pid_t *out, int max) {
    AudioObjectID list[512];
    UInt32 size = sizeof list;
    AudioObjectPropertyAddress a = at(kAudioHardwarePropertyProcessObjectList, kAudioObjectPropertyScopeGlobal);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &a, 0, NULL, &size, list) != noErr) return 0;
    int n = 0;
    for (UInt32 i = 0; i < size / sizeof *list && n < max; i++) {
        UInt32 playing = 0, listening = 0;
        pid_t pid = 0;
        char bundle[256] = "";
        get(list[i], kAudioProcessPropertyIsRunningOutput, kAudioObjectPropertyScopeGlobal, &playing, sizeof playing);
        if (!playing) continue;
        get(list[i], kAudioProcessPropertyIsRunningInput, kAudioObjectPropertyScopeGlobal, &listening, sizeof listening);
        get_string(list[i], kAudioProcessPropertyBundleID, bundle, sizeof bundle);
        if (listening || strcasestr(bundle, "systemsound")) continue;
        if (get(list[i], kAudioProcessPropertyPID, kAudioObjectPropertyScopeGlobal, &pid, sizeof pid)) out[n++] = pid;
    }
    return n;
}

// MARK: Media keys

static bool send_media(int command) {
    static bool (*send)(int, CFDictionaryRef);
    if (!send) {
        void *h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
        if (h) *(void **)&send = dlsym(h, "MRMediaRemoteSendCommand");
    }
    return send && send(command, NULL);
}
bool media_play(void) { return send_media(0); }
bool media_pause(void) { return send_media(1); }
