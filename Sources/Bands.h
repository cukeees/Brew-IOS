#pragma once
#include <math.h>
#include <stdint.h>
#define CHANNELS 12
typedef struct {
    float gain[CHANNELS],a[CHANNELS],b[CHANNELS],s1[CHANNELS],s2[CHANNELS],level[CHANNELS];
} Bands;
static void setupBands(Bands *d,float rate){
    *d=(Bands){0};
    for(int k=0;k<CHANNELS;k++){
        float w=6.2831853f*fminf(55*exp2f(k*.70f)/rate,.46f);
        float alpha=sinf(w)*.28f;
        d->gain[k]=alpha/(1+alpha);
        d->a[k]=2*cosf(w)/(1+alpha);
        d->b[k]=(1-alpha)/(1+alpha);
    }
}
static void analyze(Bands *d,const void *ptr,int count,int stride,int bits){
    if(count<=0)return;
    for(int k=0;k<CHANNELS;k++){
        float power=0,u=d->s1[k],v=d->s2[k];
        for(int i=0;i<count;i++){
            int j=i*stride;
            float x=bits==32?((const float*)ptr)[j]:((const int16_t*)ptr)[j]/32768.f;
            float y=x*d->gain[k]+u;
            u=d->a[k]*y+v;
            v=-x*d->gain[k]-d->b[k]*y;
            power+=y*y;
        }
        d->s1[k]=u; d->s2[k]=v;
        float value=fminf(1,sqrtf(sqrtf(power/count))*1.9f);
        d->level[k]=fmaxf(value,d->level[k]*.83f);
    }
}
