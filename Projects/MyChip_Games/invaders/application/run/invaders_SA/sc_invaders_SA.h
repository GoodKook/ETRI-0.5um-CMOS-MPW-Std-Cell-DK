//
// Filename: sc_invaders_SA.h
//

#ifndef _SC_invaders_SA_H_
#define _SC_invaders_SA_H_

#include <systemc.h>
#include "invaders.h"
#include "sc_keyboard.h"

SC_MODULE(sc_invaders_SA)
{
    sc_clock                clk;        // Virtual Clock

    sc_signal<bool>         reset;      // Reset
    sc_signal<bool>         btn_left;   // Button Left
    sc_signal<bool>         btn_right;  // Button Right
    sc_signal<bool>         game_new;   // Button New

    invaders*               u_invaders;
    sc_keyboard*            u_sc_keyboard;

    void Test_Gen(void);

    SC_CTOR(sc_invaders_SA):clk("clk", 100, SC_NS, 0.5, 0.0, SC_NS, false)
    {
        SC_THREAD(Test_Gen);
        sensitive << clk;

        // Instantiate DUT ------------------------------------
        u_invaders = new invaders("u_invaders");
        u_invaders->clk(clk);
        u_invaders->reset(reset);
        u_invaders->btn_left(btn_left);
        u_invaders->btn_right(btn_right);
        u_invaders->game_new(game_new);
        // Instantiate Keyboard --------------------------------
        u_sc_keyboard = new sc_keyboard("u_sc_keyboard");
        u_sc_keyboard->clk(clk);
        u_sc_keyboard->btn_left(btn_left);
        u_sc_keyboard->btn_right(btn_right);
        u_sc_keyboard->game_new(game_new);
    }
};
#endif
