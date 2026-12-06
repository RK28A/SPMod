#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
#import "Core/SGCore.h"
#import "Core/SGAppState.h"
#import "Flashlight.h"

static const NSTimeInterval kFlash = 0.06, kGap = 0.14;

static void setLight(AVCaptureDevice *device, float level) {
    NSError *error = nil;
    if (![device lockForConfiguration:&error]) return;
    if (level <= 0) device.torchMode = AVCaptureTorchModeOff;
    else [device setTorchModeOnWithLevel:MIN(AVCaptureMaxAvailableTorchLevel, MAX(0.05f, level)) error:&error];
    [device unlockForConfiguration];
}

void SGFlashlightBeat(float intensity) {
    static CFTimeInterval last;
    static NSUInteger flash;
    if (!SGFlag(SGKeyFlashlightBeat, NO) || SGAppInBackground()) return;
    if (NSProcessInfo.processInfo.lowPowerModeEnabled || NSProcessInfo.processInfo.thermalState >= NSProcessInfoThermalStateSerious) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last < kGap) return;
    last = now;
    AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
    if (!device.hasTorch || !device.isTorchAvailable) return;
    NSUInteger this = ++flash;
    setLight(device, 0.25f + 0.75f * MIN(1, MAX(0, intensity)));
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kFlash * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (this == flash) setLight(device, 0);
    });
    static dispatch_once_t once;
    dispatch_once(&once, ^{ SGLog(@"flashlight: flashing on the beat"); });
}
