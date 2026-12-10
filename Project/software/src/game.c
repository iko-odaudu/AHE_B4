#include "game.h"

void game_init(Game *g){
    *g=(Game){.page=HOME,.axis=1,.seed=42};
}
static int sample(int axis,const Input *i){
    int v=i->xyz[axis>=3];
    return (axis==2 || axis==4)?-v:v;
}
static int next_lane(Game *g){
    g->seed=g->seed*1664525u+1013904223u;
    return (int)((g->seed>>16)%3);
}
static void start(Game *g,const Input *i){
    g->page=RACE;
    g->lane=1;
    g->x=160;
    g->phase=g->score=g->meters=0;
    g->zero=sample(g->axis,i);
    g->tilt=g->neutral=0;
    g->armed=1;
    for(int k=0;k<3;k++) g->cars[k]=(Traffic){48-108*k,next_lane(g)};
}
static int tilt_direction(Game *g,const Input *i){
    if(!g->axis || !i->valid) return 0;
    int delta=sample(g->axis,i)-g->zero;
    g->tilt+=(delta-g->tilt)/4;
    if(g->tilt>-75 && g->tilt<75){
        if(g->neutral<3) ++g->neutral;
        if(g->neutral==3) g->armed=1;
    }else g->neutral=0;
    if(g->armed && (g->tilt>180 || g->tilt< -180)){
        g->armed=0;
        return g->tilt>0?1:-1;
    }
    return 0;
}
static void drive(Game *g,const Input *i,unsigned edge){
    int d=tilt_direction(g,i);
    if(i->keys&(LEFT|RIGHT)) d=!!(edge&RIGHT)-!!(edge&LEFT);
    if(g->lane+d>=0 && g->lane+d<3) g->lane+=d;
    int target=100+60*g->lane;
    if(g->x<target) g->x+=6;
    if(g->x>target) g->x-=6;
    int speed=g->hard?3:2;
    g->phase+=speed;
    if(g->phase>=48) g->phase-=48;
    if(g->phase%6==0) ++g->meters; /* six road pixels per metre */
    if(g->meters>g->best) g->best=g->meters;
    for(int k=0;k<3;k++){
        Traffic *t=&g->cars[k];
        int before=t->y;
        t->y+=speed;
        int dx=g->x-(100+60*t->lane);
        if(dx>-16 && dx<16 && t->y>164 && t->y<220) g->page=CRASH;
        if(before<220 && t->y>=220) ++g->score;
        if(t->y>=240){
            t->y-=324;
            t->lane=next_lane(g);
        }
    }
}
void game_step(Game *g,const Input *i){
    unsigned edge=i->keys & ~g->previous;
    g->previous=i->keys;
    int dir=!!(edge&DOWN)-!!(edge&UP);
    if(g->page==HOME){
        g->cursor=(g->cursor+dir+4)%4;
        if(edge&OK){
            if(!g->cursor) start(g,i);
            else {g->page=(Screen)g->cursor;g->cursor=0;}
        }
    }else if(g->page==SETTINGS){
        if(edge&OK){g->page=HOME;g->cursor=1;return;}
        g->cursor=(g->cursor+dir+2)%2;
        int change=!!(edge&RIGHT)-!!(edge&LEFT);
        if(g->cursor) g->axis=(g->axis+change+5)%5;
        else if(change) g->hard^=1;
    }else if(g->page==TEST || g->page==INFO){
        if(edge&OK){g->cursor=(int)g->page;g->page=HOME;}
    }else if(edge&DOWN){
        g->page=HOME;g->cursor=0;
    }else if(g->page==CRASH){
        if(edge&OK) start(g,i);
    }else drive(g,i,edge);
}
