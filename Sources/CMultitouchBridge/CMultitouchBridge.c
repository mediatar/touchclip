#include "CMultitouchBridge.h"

#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <pthread.h>
#include <stddef.h>
#include <unistd.h>

#define MT_MAX_DEVICES 16

typedef void *MTDeviceRef;
typedef int32_t (*MTContactCallbackFunction)(MTDeviceRef device, const MTTouch *data, int32_t nFingers, double timestamp, int32_t frame);

typedef CFArrayRef (*MTDeviceCreateListFn)(void);
typedef MTDeviceRef (*MTDeviceCreateDefaultFn)(void);
typedef void (*MTRegisterContactFrameCallbackFn)(MTDeviceRef device, MTContactCallbackFunction callback);
typedef void (*MTUnregisterContactFrameCallbackFn)(MTDeviceRef device, MTContactCallbackFunction callback);
typedef void (*MTDeviceStartFn)(MTDeviceRef device, int32_t mode);
typedef void (*MTDeviceStopFn)(MTDeviceRef device);

static pthread_mutex_t gLock = PTHREAD_MUTEX_INITIALIZER;
static void *gFrameworkHandle = NULL;
static MTDeviceCreateListFn gMTDeviceCreateList = NULL;
static MTDeviceCreateDefaultFn gMTDeviceCreateDefault = NULL;
static MTRegisterContactFrameCallbackFn gMTRegisterContactFrameCallback = NULL;
static MTUnregisterContactFrameCallbackFn gMTUnregisterContactFrameCallback = NULL;
static MTDeviceStartFn gMTDeviceStart = NULL;
static MTDeviceStopFn gMTDeviceStop = NULL;

static MTDeviceRef gDevices[MT_MAX_DEVICES];
static int32_t gDeviceCount = 0;
static MTBridgeFrameHandler gHandler = NULL;

static int loadFrameworkSymbols(void) {
    if (gFrameworkHandle != NULL) {
        return 1;
    }

    const char *path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport";
    void *handle = dlopen(path, RTLD_LAZY);
    if (handle == NULL) {
        return 0;
    }

    gMTDeviceCreateList = (MTDeviceCreateListFn)dlsym(handle, "MTDeviceCreateList");
    gMTDeviceCreateDefault = (MTDeviceCreateDefaultFn)dlsym(handle, "MTDeviceCreateDefault");
    gMTRegisterContactFrameCallback = (MTRegisterContactFrameCallbackFn)dlsym(handle, "MTRegisterContactFrameCallback");
    gMTUnregisterContactFrameCallback = (MTUnregisterContactFrameCallbackFn)dlsym(handle, "MTUnregisterContactFrameCallback");
    gMTDeviceStart = (MTDeviceStartFn)dlsym(handle, "MTDeviceStart");
    gMTDeviceStop = (MTDeviceStopFn)dlsym(handle, "MTDeviceStop");

    if (gMTRegisterContactFrameCallback == NULL ||
        gMTUnregisterContactFrameCallback == NULL ||
        gMTDeviceStart == NULL ||
        gMTDeviceStop == NULL ||
        (gMTDeviceCreateList == NULL && gMTDeviceCreateDefault == NULL)) {
        dlclose(handle);
        return 0;
    }

    gFrameworkHandle = handle;
    return 1;
}

static int32_t mtTrampolineCallback(MTDeviceRef device, const MTTouch *data, int32_t nFingers, double timestamp, int32_t frame) {
    (void)device;
    pthread_mutex_lock(&gLock);
    MTBridgeFrameHandler handler = gHandler;
    pthread_mutex_unlock(&gLock);

    if (handler != NULL) {
        handler(data, nFingers, timestamp, frame);
    }
    return 0;
}

static void stopLocked(void) {
    gHandler = NULL;

    if (gDeviceCount > 0) {
        if (gMTUnregisterContactFrameCallback != NULL) {
            for (int32_t i = 0; i < gDeviceCount; i++) {
                if (gDevices[i] != NULL) {
                    gMTUnregisterContactFrameCallback(gDevices[i], mtTrampolineCallback);
                }
            }
        }

        pthread_mutex_unlock(&gLock);
        usleep(50000);
        pthread_mutex_lock(&gLock);

        if (gMTDeviceStop != NULL) {
            for (int32_t i = 0; i < gDeviceCount; i++) {
                if (gDevices[i] != NULL) {
                    gMTDeviceStop(gDevices[i]);
                    CFRelease((CFTypeRef)gDevices[i]);
                    gDevices[i] = NULL;
                }
            }
        }
        gDeviceCount = 0;
    }
}

int32_t MTBridgeStart(MTBridgeFrameHandler handler) {
    pthread_mutex_lock(&gLock);

    if (!loadFrameworkSymbols()) {
        pthread_mutex_unlock(&gLock);
        return -1;
    }

    stopLocked();
    gHandler = handler;

    CFArrayRef deviceList = NULL;
    if (gMTDeviceCreateList != NULL) {
        deviceList = gMTDeviceCreateList();
    }

    if (deviceList != NULL) {
        CFIndex count = CFArrayGetCount(deviceList);
        for (CFIndex i = 0; i < count && gDeviceCount < MT_MAX_DEVICES; i++) {
            MTDeviceRef dev = (MTDeviceRef)CFArrayGetValueAtIndex(deviceList, i);
            if (dev != NULL) {
                CFRetain((CFTypeRef)dev);
                gDevices[gDeviceCount++] = dev;
            }
        }
        CFRelease(deviceList);
    } else if (gMTDeviceCreateDefault != NULL) {
        MTDeviceRef dev = gMTDeviceCreateDefault();
        if (dev != NULL) {
            gDevices[gDeviceCount++] = dev;
        }
    }

    for (int32_t i = 0; i < gDeviceCount; i++) {
        gMTRegisterContactFrameCallback(gDevices[i], mtTrampolineCallback);
        gMTDeviceStart(gDevices[i], 0);
    }

    int32_t started = gDeviceCount;
    pthread_mutex_unlock(&gLock);
    return started;
}

void MTBridgeStop(void) {
    pthread_mutex_lock(&gLock);
    stopLocked();
    pthread_mutex_unlock(&gLock);
}

int32_t MTBridgeDeviceCount(void) {
    pthread_mutex_lock(&gLock);
    int32_t count = gDeviceCount;
    pthread_mutex_unlock(&gLock);
    return count;
}
