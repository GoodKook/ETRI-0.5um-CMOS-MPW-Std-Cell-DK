//
// Filename: sc_pong_vh_SA.h
//

#ifndef _SC_pong_vh_SA_H_
#define _SC_pong_vh_SA_H_

#include <systemc.h>
#include "pong_vh.h"
#include "sc_keyboard.h"

SC_MODULE(sc_pong_vh_SA)
{
    sc_clock                clk;        // Virtual Clock

    sc_signal<bool>         reset;      // Reset
    sc_signal<bool>         btn_up;     // Button Up
    sc_signal<bool>         btn_down;   // Button Down
    sc_signal<bool>         btn_left;   // Button Left
    sc_signal<bool>         btn_right;  // Button Right
    sc_signal<bool>         game_new;   // Button New

    pong_vh*                u_pong_vh;
    sc_keyboard*            u_sc_keyboard;

    void Test_Gen(void);

    SC_CTOR(sc_pong_vh_SA):clk("clk", 100, SC_NS, 0.5, 0.0, SC_NS, false)
    {
        SC_THREAD(Test_Gen);
        sensitive << clk;

        // Instantiate DUT ------------------------------------
        u_pong_vh = new pong_vh("u_pong_vh");
        u_pong_vh->clk(clk);
        u_pong_vh->reset(reset);
        u_pong_vh->btn_up(btn_up);
        u_pong_vh->btn_down(btn_down);
        u_pong_vh->btn_left(btn_left);
        u_pong_vh->btn_right(btn_right);
        u_pong_vh->game_new(game_new);
        // Instantiate Keyboard --------------------------------
        u_sc_keyboard = new sc_keyboard("u_sc_keyboard");
        u_sc_keyboard->clk(clk);
        u_sc_keyboard->btn_up(btn_up);
        u_sc_keyboard->btn_down(btn_down);
        u_sc_keyboard->btn_left(btn_left);
        u_sc_keyboard->btn_right(btn_right);
        u_sc_keyboard->game_new(game_new);
    }
};
#endif
