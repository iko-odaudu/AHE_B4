#include "game.h"
#include "io.h"
#include <assert.h>
#include <stdio.h>
static unsigned mem[65536],pos,blank;
static unsigned char rx[]={0,0,0xad,0x1d,0xf2,0,0,0,0,0,0xff,0xff,0,8,0xff,7};
static unsigned char tx[]={11,0,0,0,0,10,45,2,11,14,0,0,0,0,0,0};
uint32_t read32(uintptr_t p){
    if(p==0x16c){assert(pos<sizeof rx);return rx[pos++];}
    if(p==0x204) return ++blank==2?0:1;
    return mem[p/4];
}
void write32(uintptr_t p,uint32_t v){
    if(p==0x168 && pos<sizeof tx) {
        assert(mem[0x170/4]==~1u);
        assert(v==tx[pos]);
    }
    mem[p/4]=v;
}
void write8(uintptr_t p,uint8_t v){((uint8_t*)mem)[p]=v;}
int main(void){
    Board b={8,16,24,32,256,1};
    board_init(&b);
    write32(8,3);write32(16,7);write32(40,123);
    leds(&b,switches(&b));
    assert(buttons(&b)==3 && read32(24)==7 && ticks(&b)==123);
    assert(read32(32)==0x90 && read32(12)==UINT32_MAX);
    puts("PASS GPIO and timer mock");
    int a[3];
    assert(!accel_init(&b) && !accel_read(&b,a));
    assert(a[0]==-1 && a[1]==-2048 && a[2]==2047);
    pos=0;rx[2]=0;assert(accel_init(&b)==-2);
    pos=8;write32(0x164,1);
    assert(accel_read(&b,a)==-1 && read32(0x170)==UINT32_MAX);
    puts("PASS SPI mock");
    Display d={512};
    assert(display_start(&d)==-1);
    write32(520,0xb4c00001u);
    assert(!display_start(&d) && read32(512)==1);
    clear_screen(&d,9);
    assert(read32(0x20200)==0x09090909 && read32(0x32dfc)==0x09090909);
    assert(!put_pixel(&d,319,239,5));
    assert(((uint8_t*)mem)[0x32dff]==5 && ((uint8_t*)mem)[0x32dfe]==9);
    assert(put_pixel(&d,320,0,5)==-1 && put_pixel(&d,0,240,5)==-1);
    assert(!wait_vblank(&d,3) && wait_vblank(&d,4)==-1);
    puts("PASS display mock");
}
