//
// Filename: sc_invaders_SA.cpp
//

#include "sc_invaders_SA.h"

void sc_invaders_SA::Test_Gen()
{
    reset.write(true);

    wait(clk.posedge_event());
    wait(clk.posedge_event());
    wait(clk.posedge_event());

    reset.write(false);

    while(true)
    {
        wait(clk.posedge_event());
        usleep(50000);
    }
}
