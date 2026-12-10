#include "io.h"
enum { STATUS=4, VERSION=8, FB=0x20000, WIDTH=320, HEIGHT=240 };
int put_pixel(const Display *d,unsigned x,unsigned y,uint32_t color){
    if(x>=WIDTH || y>=HEIGHT) return -1;
    write8(d->base+FB+y*WIDTH+x,(uint8_t)color);
    return 0;
}
void clear_screen(const Display *d,uint32_t color){
    uint32_t word=(color&255u)*0x01010101u;
    for(unsigned i=0;i<WIDTH*HEIGHT;i+=4) write32(d->base+FB+i,word);
}
int display_start(const Display *d){
    if(read32(d->base+VERSION)!=0xb4c00001u) return -1;
    clear_screen(d,0);
    write32(d->base,1);
    return 0;
}
int wait_vblank(const Display *d,unsigned limit){
    int seen_low=0;
    while(limit--){
        if(!(read32(d->base+STATUS)&1)) seen_low=1;
        else if(seen_low) return 0;
    }
    return -1;
}

#include "console.h"
enum { NIGHT=1, INK=0x25, SKY=0x42, PINK=0xe9, GOLD=0xf8, ICE=0x5f,
       WHITE=255, ROAD=0x49, MUTED=0xb7 };
/* Five columns, seven bits per column. A-Z followed by digits. */
static const uint8_t font[][5]={
 {126,9,9,9,126},{127,73,73,73,54},{62,65,65,65,34},{127,65,65,34,28},
 {127,73,73,73,65},{127,9,9,9,1},{62,65,73,73,122},{127,8,8,8,127},
 {65,65,127,65,65},{32,64,65,63,1},{127,8,20,34,65},{127,64,64,64,64},
 {127,2,12,2,127},{127,4,8,16,127},{62,65,65,65,62},{127,9,9,9,6},
 {62,65,81,33,94},{127,9,25,41,70},{70,73,73,73,49},{1,1,127,1,1},
 {63,64,64,64,63},{31,32,64,32,31},{127,32,24,32,127},{99,20,8,20,99},
 {3,4,120,4,3},{97,81,73,69,67},
 {62,81,73,69,62},{0,66,127,64,0},{98,81,73,73,70},{34,65,73,73,54},
 {24,20,18,127,16},{39,69,69,69,57},{60,74,73,73,48},{1,113,9,5,3},
 {54,73,73,73,54},{6,73,73,41,30},{8,8,8,8,8}
};
static void rect(const Display *d,int x,int y,int w,int h,unsigned c){
    if(x<0 || y<0 || x+w>320 || y+h>240) return;
    uint32_t packed=c*0x01010101u;
    uintptr_t a=d->base+FB+y*320+x;
    while(h--){
        uintptr_t p=a;
        int n=w;
        while(n && (p&3)){write8(p++,c);n--;}
        while(n>=4){write32(p,packed);p+=4;n-=4;}
        while(n-->0) write8(p++,c);
        a+=320;
    }
}
static void text(const Display *d,int x,int y,const char *s,int scale,int c){
    for(;*s;s++,x+=6*scale){
        if(*s==' ') continue;
        int n=*s=='-'?36:*s>='A'?*s-'A':26+*s-'0';
        if(n<0 || n>36) continue;
        for(int j=0;j<5;j++) for(int k=0;k<7;k++)
            if(font[n][j]&(1<<k)) rect(d,x+j*scale,y+k*scale,scale,scale,c);
    }
}
static void number(const Display *d,int x,int y,int value,int width,int c){
    char s[10];
    s[width]=0;
    unsigned n=value<0?(unsigned)-value:(unsigned)value;
    for(int k=width-1;k>=0;k--){
        s[k]='0'+n%10;
        n/=10;
        if(!n){if(value<0 && k) s[--k]='-';while(k) s[--k]=' ';break;}
    }
    text(d,x,y,s,1,c);
}
#define R(x,y,w,h,c) rect(d,x,y,w,h,c)
#define T(x,y,s,c) text(d,x,y,s,1,c)
#define N(x,y,v,w,c) number(d,x,y,v,w,c)
void draw_sprite(const Display *d,int cx,int y,unsigned body){
    /* 18 by 30 roadster, transparent corners, clipped at track edges. */
    static const char *rows[]={
        "  WWWWW  "," WBBBBBW "," BBBWBBB ","KBBBWBBBK","KBBBBBBBK",
        " BKKKKKB "," BKIIIKB "," BBKKKBB "," BBBWBBB ","KBBBWBBBK",
        " KBKKKBK "," BIIIIIB "," BBBBBBB "," RRBWBRR "," KK   KK "};
    for(int r=0;r<15;r++){
        int sy=y+r*2;
        for(int j=0;j<9;j++){
            char p=rows[r][j];
            if(p==' ') continue;
            unsigned color=p=='B'?body:p=='K'?0:p=='I'?ICE:p=='R'?0xe0:WHITE;
            for(int z=0;z<2;z++) if(sy+z>=24 && sy+z<240)
                R(cx-9+2*j,sy+z,2,1,color);
        }
    }
}
static void banner(const Display *d){
    R(0,0,320,78,SKY);
    for(int k=0;k<40;k++) R((k*71)%319,(k*31)%49,1,1,MUTED);
    for(int y=-29;y<=29;y++){
        int x=0;
        while(x*x+y*y<841) x++;
        if(y<0 || y%5<3) R(264-x,39+y,2*x,1,y<0?GOLD:PINK);
    }
    for(int j=0;j<32;j++){
        int h=6+(j*17)%19;
        R(j*10,78-h,10,h,NIGHT);
        for(int k=4;k<h;k+=5) R(j*10+2,78-k,3,1,ICE);
    }
    T(20,12,"B4   RETRO CONSOLE",ICE);
    text(d,21,30,"NIGHT RUN",3,PINK);
    text(d,19,28,"NIGHT RUN",3,WHITE);
    R(0,78,320,2,PINK);
}
static void menu(const Display *d,const Game *g,const Input *i){
    static const char *items[]={"GAMES","SETTINGS","HARDWARE TEST","SYSTEM INFO"};
    static const char *axes[]={"OFF","X","-X","Y","-Y"};
    if(g->page==HOME){
        for(int k=0;k<4;k++){
            int y=92+28*k,selected=g->cursor==k;
            R(18,y,284,23,selected?ICE:INK);
            R(18,y,4,23,selected?WHITE:PINK);
            T(31,y+8,items[k],selected?NIGHT:WHITE);
            if(!k) T(214,y+8,"NIGHT RUN",selected?NIGHT:ICE);
        }
        T(20,218,"UP DOWN   SELECT",MUTED);
        T(206,218,"CENTER   OPEN",GOLD);
    }else{
        text(d,20,94,items[g->page],2,WHITE);
        if(g->page==SETTINGS){
            for(int k=0;k<2;k++){
                int y=122+30*k;
                R(18,y,284,24,g->cursor==k?SKY:INK);
                T(30,y+8,k?"TILT AXIS":"DIFFICULTY",WHITE);
                T(213,y+8,k?axes[g->axis]:g->hard?"HARD":"NORMAL",GOLD);
            }
            T(20,190,"LEFT RIGHT   CHANGE    START LEVEL",MUTED);
        }else if(g->page==INFO){
            T(20,126,"MICROBLAZE    100 MHZ    128 KB",ICE);
            T(20,146,"RGB332    320 X 240    VGA 2X",ICE);
            T(20,166,"CONSOLE V2    DISPLAY V1",ICE);
            T(20,186,"BEST DISTANCE",WHITE);N(130,186,g->best,7,GOLD);T(178,186,"M",GOLD);
        }else{
            R(18,119,284,88,INK);
            T(28,128,"BUTTONS",WHITE);N(84,128,i->keys,2,ICE);
            T(146,128,"SWITCHES",WHITE);N(214,128,i->sw,5,ICE);
            T(28,150,i->valid?"ADXL362   OK":"ADXL362   OFFLINE",GOLD);
            if(i->valid) for(int k=0;k<3;k++){
                T(28+k*84,171,k==0?"X":k==1?"Y":"Z",WHITE);
                N(41+k*84,171,i->xyz[k],5,ICE);
            }
            T(28,191,"FPS",WHITE);N(60,191,i->fps,3,ICE);
        }
        T(20,218,"CENTER   BACK",GOLD);
    }
}
static void erase_car(const Display *d,int x,int y){
    int top=y<24?24:y, bottom=y+30>240?240:y+30;
    if(bottom>top) R(x-9,top,18,bottom-top,ROAD);
}
static void track(const Display *d,const Game *g,const Game *prev,int fresh,const Input *i){
    if(fresh){
        R(70,24,180,216,ROAD);
        for(int side=0;side<2;side++){
            int x=side?250:62;
            R(x,24,8,216,PINK);
            for(int k=0;k<9;k++) R(x,24+24*k,8,12,WHITE);
            for(int k=0;k<9;k++) R(side?266:18,32+24*k,36,2,SKY);
        }
        T(12,9,"DIST",ICE);T(86,9,"M",WHITE);T(117,9,"PASS",ICE);T(249,9,"FPS",ICE);
        T(12,218,"DOWN",GOLD);T(12,229,"MENU",MUTED);
    }else{
        erase_car(d,prev->x,192);
        for(int k=0;k<3;k++) erase_car(d,100+60*prev->cars[k].lane,prev->cars[k].y);
    }
    for(int x=128;x<=188;x+=60){
        R(x,24,4,216,ROAD);
        for(int y=g->phase-24;y<240;y+=48){
            int a=y<24?24:y,b=y+20>240?240:y+20;
            if(b>a) R(x,a,4,b-a,MUTED);
        }
    }
    for(int k=0;k<3;k++) if(g->cars[k].y> -6)
        draw_sprite(d,100+60*g->cars[k].lane,g->cars[k].y,k==0?PINK:k==1?GOLD:0x83);
    draw_sprite(d,g->x,192,0x1e);
    R(42,8,42,9,NIGHT);N(42,9,g->meters,7,WHITE);
    R(148,8,36,9,NIGHT);N(148,9,g->score,6,WHITE);
    R(272,8,24,9,NIGHT);N(272,9,i->fps,3,GOLD);
    if(g->page==CRASH){
        R(45,76,230,88,NIGHT);R(45,76,230,3,PINK);
        text(d,101,93,"CRASH",4,PINK);
        T(69,139,"CENTER RETRY     DOWN MENU",WHITE);
    }
}
void render(const Display *d,const Game *g,const Input *i){
    static Game prev;
    static int started;
    int fresh=!started || g->page!=prev.page;
    if(fresh) clear_screen(d,NIGHT);
    if(g->page==RACE || g->page==CRASH){
        if(fresh || g->page==RACE) track(d,g,&prev,fresh,i);
    }else{
        if(fresh) banner(d);
        if(fresh || g->cursor!=prev.cursor || g->hard!=prev.hard ||
           g->axis!=prev.axis || g->page==TEST) menu(d,g,i);
    }
    prev=*g;
    started=1;
}
