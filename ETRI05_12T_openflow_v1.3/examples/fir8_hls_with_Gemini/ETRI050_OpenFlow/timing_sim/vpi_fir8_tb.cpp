//=======================================================================
// Co-Simulation of SystemC VPI+iVerilog
// Filename: vpi_fir8_tb.cpp
// Purpose: Instantiate SC Testbench,
//          Read HDL signal via VPI call-back & Write to SC signals
// Author: GoodKook, goodkook@gmail.com
// History: 2026, Jul. 31
//

#include <systemc.h>
#include "sc_fir8_TB.h"

#include "vpi_fir8_tb_ports.h"
#include "vpi_fir8_tb_exports.h"

#define CLOCK_PERIOD    50
#define SC_TIME_UNIT    SC_NS

// Instantiate SystemC TB module
sc_fir8_TB*  u_sc_fir8_TB;

// Init. SystemC
void init_sc()
{
    // Instantiate SystemC TB
    u_sc_fir8_TB = new sc_fir8_TB("u_sc_fir8_TB");

    // Initialize SC
    sc_start(0,SC_NS);
    cout<<"#"<<sc_time_stamp()<<" SystemC started"<<endl;
}

// Call-Back: Read from HDL & Drive SystemC TB
void sample_hdl(void *In_vector)
{
    IN_VECTOR *p = (IN_VECTOR *)In_vector;
    u_sc_fir8_TB->out_valid.write(p->out_valid);
    u_sc_fir8_TB->y.write(p->y);
}
// Call-Back: Read from SystemC TB & Drive HDL
void drive_hdl(void *Out_vector)
{
    OUT_VECTOR *p   = (OUT_VECTOR *)Out_vector;
    p->end_of_sim   = u_sc_fir8_TB->sc_Stopped.read();
    p->clk          = u_sc_fir8_TB->clk.read();
    p->rst_n        = u_sc_fir8_TB->rst_n.read();
    p->in_valid     = u_sc_fir8_TB->in_valid.read();
    p->x            = u_sc_fir8_TB->x.read();
}
// Advance SystemC kernel
void exec_sc(void *invector, void *outvector)
{
    sample_hdl(invector);
    drive_hdl(outvector);
    if (!u_sc_fir8_TB->sc_Stopped)
        sc_start(1,SC_TIME_UNIT);
}

void exit_sc()
{
    cout<<"#"<<sc_time_stamp()<<" SystemC stopped"<<endl;
    sc_stop();
}

