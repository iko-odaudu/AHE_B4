#ifndef B4_CONSOLE_H
#define B4_CONSOLE_H
#include "io.h"
#include "game.h"
void draw_sprite(const Display *d,int cx,int y,unsigned body);
void render(const Display *d,const Game *g,const Input *i);
void read_input(const Board *b,Input *i);
typedef struct {uint32_t start;unsigned count,value;} FrameRate;
static inline void frame_done(FrameRate *f,uint32_t now){
    uint32_t elapsed=now-f->start;
    ++f->count;
    if(elapsed>=100000000u){
        unsigned ms=elapsed/100000u;
        f->value=(1000u*f->count+ms/2)/ms;
        f->count=0;
        f->start=now;
    }
}
#endif
