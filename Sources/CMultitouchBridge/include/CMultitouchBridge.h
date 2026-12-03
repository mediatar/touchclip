#ifndef CMULTITOUCH_BRIDGE_H
#define CMULTITOUCH_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    float x;
    float y;
} MTPoint;

typedef struct {
    MTPoint position;
    MTPoint velocity;
} MTVector;

typedef struct {
    int32_t  frame;
    double   timestamp;
    int32_t  pathIndex;
    int32_t  state;
    int32_t  fingerID;
    int32_t  handID;
    MTVector normalizedVector;
    float    zTotal;
    int32_t  field9;
    float    angle;
    float    majorAxis;
    float    minorAxis;
    MTVector absoluteVector;
    int32_t  field14;
    int32_t  field15;
    float    zDensity;
} MTTouch;

_Static_assert(sizeof(MTTouch) == 96, "MTTouch struct must be 96 bytes");

typedef void (*MTBridgeFrameHandler)(const MTTouch *touches, int32_t count, double timestamp, int32_t frame);

/// Starts listening on all connected multitouch trackpad devices.
/// Returns the number of devices started, or -1 if MultitouchSupport failed to load.
int32_t MTBridgeStart(MTBridgeFrameHandler handler);

/// Unregisters callbacks and stops all active multitouch devices.
void MTBridgeStop(void);

/// Returns the current number of active trackpad devices.
int32_t MTBridgeDeviceCount(void);

#ifdef __cplusplus
}
#endif

#endif /* CMULTITOUCH_BRIDGE_H */
