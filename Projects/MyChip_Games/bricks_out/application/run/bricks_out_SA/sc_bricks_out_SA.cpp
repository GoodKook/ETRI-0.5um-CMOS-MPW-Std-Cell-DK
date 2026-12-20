//
// Filename: sc_bricks_out_SA.cpp
//

#include "sc_bricks_out_SA.h"

void sc_bricks_out_SA::Test_Gen()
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
