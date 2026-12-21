//
// Filename: sc_dino_run_SA.cpp
//

#include "sc_dino_run_SA.h"

void sc_dino_run_SA::Test_Gen()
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
