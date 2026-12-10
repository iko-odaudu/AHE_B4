#include <assert.h>
#include <stdlib.h>
#include <string.h>
#define main board_main
#include "../src/main.c"
#undef main
static uint8_t fb[320*240];
static unsigned frame,vs,led,enabled,rxpos;
uint32_t read32(uintptr_t p){
    static const unsigned id[]={0,0,0xad,0x1d,0xf2};
    if(p==VIDEO_BASE+8) return 0xb4c00001u;
    if(p==VIDEO_BASE+4) return vs++%2;
    if(p==SPI_BASE+0x64) return 0;
    if(p==SPI_BASE+0x6c){unsigned n=rxpos++;return n<5?id[n]:0;}
    if(p==SWITCH_DATA) return 0x55;
    if(p==BUTTON_DATA) return frame==4?1:frame==6?4:0;
    if(p==TIMER_BASE+8){
        if(frame==2) assert(enabled && fb[105*320+100]==0x5f);
        if(frame==4) assert(fb[195*320+156]==0x1e);
        if(frame==24) assert(fb[195*320+96]==0x1e && fb[195*320+156]==0x49);
        if(frame==25){assert(led==0x55 && rxpos==104);puts("PASS simulated board");exit(0);}
        return 840000u*frame++;
    }
    abort();
}
void write8(uintptr_t p,uint8_t v){
    uintptr_t i=p-VIDEO_BASE-0x20000;
    assert(i<sizeof fb);
    fb[i]=v;
}
void write32(uintptr_t p,uint32_t v){
    if(p==LED_DATA) led=v;
    if(p==VIDEO_BASE) enabled=v;
    if(p>=VIDEO_BASE+0x20000){
        uintptr_t i=p-VIDEO_BASE-0x20000;
        assert(i<=sizeof fb-4);
        memcpy(fb+i,&v,4);
    }
}
int main(void){return board_main();}
