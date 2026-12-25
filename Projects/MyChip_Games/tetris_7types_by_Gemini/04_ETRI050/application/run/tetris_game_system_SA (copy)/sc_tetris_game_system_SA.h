//
// Filename: sc_tetris_game_system_SA.h
//

#ifndef _SC_tetris_game_system_SA_H_
#define _SC_tetris_game_system_SA_H_

#include <systemc.h>
#include "tetris_game_system.h"
#include "sc_keyboard.h"

SC_MODULE(sc_tetris_game_system_SA)
{
    sc_clock                clk;        // Virtual Clock
    sc_signal<bool>         rst_n;
    sc_signal<bool>         btn_up;
    sc_signal<bool>         btn_down;
    sc_signal<bool>         btn_left;
    sc_signal<bool>         btn_right;

    tetris_game_system*     u_tetris_game_system;
    sc_keyboard*            u_sc_keyboard;

    //void Test_Gen(void);

    SC_CTOR(sc_tetris_game_system_SA):clk("clk", 100, SC_NS, 0.5, 0.0, SC_NS, false)
    {
        SC_THREAD(Test_Gen);
        sensitive << clk;

        // Instantiate DUT ------------------------------------
        u_tetris_game_system = new tetris_game_system("u_tetris_game_system");
        u_tetris_game_system->clk(clk);
        u_tetris_game_system->rst_n(rst_n);
        u_tetris_game_system->btn_up(btn_up);
        u_tetris_game_system->btn_down(btn_down);
        u_tetris_game_system->btn_left(btn_left);
        u_tetris_game_system->btn_right(btn_right);
        // Instantiate Keyboard --------------------------------
        u_sc_keyboard = new sc_keyboard("u_sc_keyboard");
        u_sc_keyboard->clk(clk);
        u_sc_keyboard->rst_n(rst_n);
        u_sc_keyboard->btn_up(btn_up);
        u_sc_keyboard->btn_down(btn_down);
        u_sc_keyboard->btn_left(btn_left);
        u_sc_keyboard->btn_right(btn_right);
    }
};
#endif
