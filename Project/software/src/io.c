#include "io.h"
uint32_t buttons(const Board *b){return read32(b->buttons);}
uint32_t switches(const Board *b){return read32(b->switches);}
void leds(const Board *b,uint32_t value){write32(b->leds,value);}
uint32_t ticks(const Board *b){return read32(b->timer+8);}
void board_init(const Board *b){
    write32(b->buttons+4,UINT32_MAX);
    write32(b->switches+4,UINT32_MAX);
    leds(b,0);
    write32(b->leds+4,0);
    write32(b->timer,0);
    write32(b->timer+4,0);
    write32(b->timer,0x20); /* LOAD */
    write32(b->timer,0x90); /* enable, reload, count up */
}
/* AXI Quad SPI, standard mode 0, 8 bits, manual active-low SS.
   One byte at a time so FIFO depth is immaterial. */
enum { CTRL=0x60, STATUS=0x64, TX=0x68, RX=0x6c, SS=0x70,
       MASTER_ON=0x86, INHIBIT=0x100, RX_EMPTY=1 };
static int transfer(const Board *b,uint8_t *data,unsigned n){
    uintptr_t p=b->spi;
    write32(p+SS,~b->select);
    write32(p+CTRL,MASTER_ON);
    int rc=0;
    for(unsigned i=0;i<n;i++){
        write32(p+TX,data[i]);
        unsigned limit=100000;
        while(read32(p+STATUS)&RX_EMPTY){
            if(!--limit){rc=-1;goto done;}
        }
        data[i]=(uint8_t)read32(p+RX);
    }
done:
    write32(p+CTRL,MASTER_ON|INHIBIT);
    write32(p+SS,UINT32_MAX);
    return rc;
}
int accel_init(const Board *b){
    write32(b->spi+0x40,0x0a); /* software reset */
    write32(b->spi+CTRL,MASTER_ON|INHIBIT);
    write32(b->spi+SS,UINT32_MAX);
    uint8_t id[]={0x0b,0,0,0,0};
    if(transfer(b,id,sizeof id)) return -1;
    if(id[2]!=0xad || id[3]!=0x1d || id[4]!=0xf2) return -2;
    uint8_t enable[]={0x0a,0x2d,2};
    return transfer(b,enable,sizeof enable);
}
int accel_read(const Board *b,int xyz[3]){
    uint8_t a[8]={0x0b,0x0e};
    if(transfer(b,a,sizeof a)) return -1;
    for(int i=0;i<3;i++){
        int v=a[2+i*2] | ((a[3+i*2]&15)<<8);
        xyz[i]=v>=2048?v-4096:v;
    }
    return 0;
}
