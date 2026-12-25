//
// Filename: sc_tetris_game_system_SA.cpp
//

#include "sc_tetris_game_system_SA.h"

void sc_tetris_game_system_SA::Test_Gen()
{
    rst_n.write(false);
    wait(clk.posedge_event());
    wait(clk.posedge_event());
    wait(clk.posedge_event());
    rst_n.write(true);

    while(true)
    {
        wait(clk.posedge_event());
    }
}
