#ifndef B4_GAME_H
#define B4_GAME_H
#include <stdint.h>
enum { OK=1, UP=2, LEFT=4, RIGHT=8, DOWN=16 };
typedef enum { HOME, SETTINGS, TEST, INFO, RACE, CRASH } Screen;
typedef struct { int y,lane; } Traffic;
typedef struct {
    Screen page;
    int cursor,hard,axis,zero,tilt,neutral,armed,x,lane,phase;
    unsigned previous,meters,score,best;
    uint32_t seed;
    Traffic cars[3];
} Game;
typedef struct {
    unsigned keys,sw,fps;
    int xyz[3],valid;
} Input;
void game_init(Game *g);
void game_step(Game *g,const Input *in);
#endif
