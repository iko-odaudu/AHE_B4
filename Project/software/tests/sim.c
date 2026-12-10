#include "console.h"
#include <assert.h>
#include <string.h>
static uint8_t fb[320*240];
static Game g;
static Display d;
static Input in;
void write32(uintptr_t p,uint32_t v){
    assert(p>=0x20000 && p<=0x32bfc && p%4==0);
    memcpy(fb+(p-0x20000),&v,4);
}
void write8(uintptr_t p,uint8_t v){
    assert(p>=0x20000 && p<=0x32bff);
    fb[p-0x20000]=v;
}
uint32_t read32(uintptr_t p){(void)p;return 0;}
void boot(void){game_init(&g);}
static uint8_t *step(unsigned keys,int tilt,unsigned fps){
    in=(Input){.keys=keys,.xyz={tilt,tilt,1000},.valid=1,.fps=fps};
    game_step(&g,&in);
    render(&d,&g,&in);
    return fb;
}
#ifdef CHECK
#include <stdio.h>
static void capture(const char *file){
    FILE *f=fopen(file,"wb"); assert(f);
    fwrite(fb,1,sizeof fb,f);fclose(f);
}
static void tap(unsigned k){step(k,0,60);step(0,0,60);}
int main(void){
    boot();step(0,0,60);capture("home.raw");
    tap(DOWN);tap(OK);tap(RIGHT);assert(g.hard);
    tap(DOWN);tap(RIGHT);assert(g.axis==2);capture("settings.raw");
    tap(OK);tap(DOWN);tap(OK);assert(g.page==TEST);capture("test.raw");
    tap(OK);tap(DOWN);tap(OK);assert(g.page==INFO);capture("info.raw");
    tap(OK);tap(DOWN);tap(OK);assert(g.page==RACE);
    for(int k=0;k<12;k++) step(0,400,60);
    assert(g.lane==0 && g.x==100);
    for(int k=0;k<12;k++) step(0,0,60);
    for(int k=0;k<12;k++) step(0,-400,60);
    assert(g.lane==1 && g.x==160);
    capture("race.raw");
    g.cars[0]=(Traffic){164,1};
    step(0,0,60);assert(g.page==CRASH);capture("crash.raw");
    unsigned best=g.best;
    tap(OK);assert(g.page==RACE && g.best==best && g.score==0);
    tap(DOWN);assert(g.page==HOME);
    boot();tap(OK);
    for(int k=0;k<60;k++){
        g.cars[0].lane=0;step(0,0,59);
    }
    assert(g.meters==20 && g.page==RACE);
    for(int k=0;k<30;k++) step(0,0,59);
    assert(g.score==1);
    in.valid=0;in.xyz[0]=1000;in.keys=RIGHT;
    game_step(&g,&in);assert(g.lane==2);
    FrameRate f={.start=UINT32_MAX-9000000u};
    for(unsigned k=1;k<=60;k++)frame_done(&f,UINT32_MAX-9000000u+k*1680000u);
    assert(f.value==60);
    for(unsigned k=0;k<5000;k++)step(g.page==CRASH?OK:k%40==0?LEFT:k%65==0?RIGHT:0,0,60);
    puts("PASS menus, tilt, crash, best, distance, pass, fallback, timer wrap and framebuffer");
}
#endif
void preview_frame(unsigned keys,int tilt,unsigned fps,uint8_t *rgb){
    const uint8_t *p=step(keys,tilt,fps);
    for(int k=0;k<320*240;k++){
        unsigned v=p[k];
        *rgb++=(v>>5)*255/7;
        *rgb++=((v>>2)&7)*255/7;
        *rgb++=(v&3)*85;
    }
}
