//
// Filename: sc_bricks_out_SA.h
//

#ifndef _SC_bricks_out_SA_H_
#define _SC_bricks_out_SA_H_

#include <systemc.h>
#include "bricks_out.h"
#include "sc_keyboard.h"

SC_MODULE(sc_bricks_out_SA)
{
    sc_clock                clk;        // Virtual Clock

    sc_signal<bool>         reset;      // Reset
    sc_signal<bool>         btn_left;   // Button Left
    sc_signal<bool>         btn_right;  // Button Right
    sc_signal<bool>         game_new;   // Button Fire

    bricks_out*             u_bricks_out;
    sc_keyboard*            u_sc_keyboard;

    void Test_Gen(void);

    SC_CTOR(sc_bricks_out_SA):clk("clk", 100, SC_NS, 0.5, 0.0, SC_NS, false)
    {
        SC_THREAD(Test_Gen);
        sensitive << clk;

        // Instantiate DUT ------------------------------------
        u_bricks_out = new bricks_out("u_bricks_out");
        u_bricks_out->clk(clk);
        u_bricks_out->reset(reset);
        u_bricks_out->btn_left(btn_left);
        u_bricks_out->btn_right(btn_right);
        u_bricks_out->game_new(game_new);
        // Instantiate Keyboard --------------------------------
        u_sc_keyboard = new sc_keyboard("u_sc_keyboard");
        u_sc_keyboard->clk(clk);
        u_sc_keyboard->btn_left(btn_left);
        u_sc_keyboard->btn_right(btn_right);
        u_sc_keyboard->game_new(game_new);
    }
};
#endif
