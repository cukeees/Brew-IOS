#include <stdbool.h>
#import <AVFoundation/AVFoundation.h>
void BrewMonitor(AVPlayerItem * _Nonnull item, AVAssetTrack * _Nonnull track);
float BrewLevel(int index);
void BrewListening(bool enabled);
