//
// Filename: sc_dino_run_SA.h
//

#ifndef _SC_dino_run_SA_H_
#define _SC_dino_run_SA_H_

#include <systemc.h>
#include "dino_run.h"
#include "sc_keyboard.h"

SC_MODULE(sc_dino_run_SA)
{
    sc_clock                clk;        // Virtual Clock

    sc_signal<bool>         reset;      // Reset
    sc_signal<bool>         btn_jump;   // Button Jump
    sc_signal<bool>         game_new;   // Button Fire

    dino_run*               u_dino_run;
    sc_keyboard*            u_sc_keyboard;

    void Test_Gen(void);

    SC_CTOR(sc_dino_run_SA):clk("clk", 100, SC_NS, 0.5, 0.0, SC_NS, false)
    {
        SC_THREAD(Test_Gen);
        sensitive << clk;

        // Instantiate DUT ------------------------------------
        u_dino_run = new dino_run("u_dino_run");
        u_dino_run->clk(clk);
        u_dino_run->reset(reset);
        u_dino_run->btn_jump(btn_jump);
        u_dino_run->game_new(game_new);
        // Instantiate Keyboard --------------------------------
        u_sc_keyboard = new sc_keyboard("u_sc_keyboard");
        u_sc_keyboard->clk(clk);
        u_sc_keyboard->btn_jump(btn_jump);
        u_sc_keyboard->game_new(game_new);
    }
};
#endif
