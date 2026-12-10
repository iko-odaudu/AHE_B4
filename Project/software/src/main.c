#include "config.h"
#include "console.h"
#include "xil_printf.h"
static const Board board={BUTTON_DATA,SWITCH_DATA,LED_DATA,TIMER_BASE,SPI_BASE,ACCEL_SS_MASK};
static const Display video={VIDEO_BASE};
void read_input(const Board *b,Input *i){
    i->keys=buttons(b)&31u;
    i->sw=switches(b)&65535u;
    leds(b,i->sw);
    if(i->valid && accel_read(b,i->xyz)) i->valid=0;
}
int main(void){
    Game game;
    Input input={0};
    game_init(&game);
    board_init(&board);
    int rc=accel_init(&board);
    input.valid=rc==0;
    int screen=display_start(&video)==0;
    xil_printf("B4 NIGHT RUN | ADXL init %d | VGA %d\r\n",rc,screen);
    uint32_t last=ticks(&board), log=last;
    FrameRate rate={.start=last};
    for(;;){
        if(screen && wait_vblank(&video,500000)){
            xil_printf("Vblank timeout. UART diagnostics only.\r\n");
            screen=0;
        }
        uint32_t now=ticks(&board);
        if(!screen && now-last<1680000u) continue;
        last=now;
        read_input(&board,&input);
        game_step(&game,&input);
        if(screen){
            render(&video,&game,&input);
            frame_done(&rate,ticks(&board));
            input.fps=rate.value;
        }
        if((!screen || game.page==TEST) && now-log>=20000000u){
            log=now;
            xil_printf("B=%x SW=%x T=%x valid=%d XYZ=%d %d %d FPS=%d\r\n",
                       input.keys,input.sw,(unsigned)now,input.valid,input.xyz[0],
                       input.xyz[1],input.xyz[2],input.fps);
        }
    }
}
