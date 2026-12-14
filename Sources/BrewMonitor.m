#import "BrewBridge.h"
#import <MediaToolbox/MediaToolbox.h>
#import <stdatomic.h>
#import "Bands.h"

// One music queue. The muted video player has no tap. Never modify the source samples.
typedef struct { Bands bands; int bits; } Analyzer;
static _Atomic float levels[CHANNELS];
static atomic_bool listening = true;
void BrewListening(bool enabled){atomic_store(&listening,enabled);if(!enabled)for(int i=0;i<CHANNELS;i++)atomic_store(&levels[i],0);}
float BrewLevel(int i){return i>=0 && i<CHANNELS ? atomic_load(&levels[i]):0;}
static void beginTap(MTAudioProcessingTapRef t,void *info,void **out){ *out=calloc(1,sizeof(Analyzer)); }
static void endTap(MTAudioProcessingTapRef t){free(MTAudioProcessingTapGetStorage(t));}
static void configureTap(MTAudioProcessingTapRef t,CMItemCount maximum,const AudioStreamBasicDescription *f){
    Analyzer *s=MTAudioProcessingTapGetStorage(t);
    if(!s)return;
    s->bits=0;
    if(f->mFormatID!=kAudioFormatLinearPCM || f->mSampleRate<=0)return;
    if((f->mFormatFlags & kAudioFormatFlagIsFloat) && f->mBitsPerChannel==32)s->bits=32;
    if((f->mFormatFlags & kAudioFormatFlagIsSignedInteger) && f->mBitsPerChannel==16)s->bits=16;
    setupBands(&s->bands,f->mSampleRate);
}
static void readTap(MTAudioProcessingTapRef t,CMItemCount count,MTAudioProcessingTapFlags flags,AudioBufferList *data,CMItemCount *n,MTAudioProcessingTapFlags *out){
    OSStatus status=MTAudioProcessingTapGetSourceAudio(t,count,data,out,NULL,n);
    if(status!=noErr){*n=0;return;}
    if(!atomic_load(&listening)||*n<=0||!data->mNumberBuffers)return;
    Analyzer *s=MTAudioProcessingTapGetStorage(t);
    AudioBuffer b=data->mBuffers[0];
    if(!s||!s->bits||!b.mData||!b.mNumberChannels||b.mDataByteSize<*n*b.mNumberChannels*(s->bits/8))return;
    analyze(&s->bands,b.mData,(int)*n,(int)b.mNumberChannels,s->bits);
    for(int k=0;k<CHANNELS;k++)atomic_store(&levels[k],s->bands.level[k]);
}
void BrewMonitor(AVPlayerItem *item,AVAssetTrack *track){
    // MediaToolbox packs this structure on 4-byte boundaries. Write each
    // field at runtime so Clang cannot emit an unaligned constant pointer table.
    MTAudioProcessingTapCallbacks cb;
    volatile MTAudioProcessingTapCallbacks *fields = &cb;
    fields->version = kMTAudioProcessingTapCallbacksVersion_0;
    fields->clientInfo = NULL;
    fields->init = beginTap;
    fields->finalize = endTap;
    fields->prepare = configureTap;
    fields->unprepare = NULL;
    fields->process = readTap;
    MTAudioProcessingTapRef tap=NULL;
    if(MTAudioProcessingTapCreate(kCFAllocatorDefault,&cb,kMTAudioProcessingTapCreationFlag_PostEffects,&tap)!=noErr)return;
    AVMutableAudioMixInputParameters *input=[AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:track];
    input.audioTapProcessor=tap;
    AVMutableAudioMix *mix=[AVMutableAudioMix audioMix];
    mix.inputParameters=@[input];
    item.audioMix=mix;
    CFRelease(tap);
}
