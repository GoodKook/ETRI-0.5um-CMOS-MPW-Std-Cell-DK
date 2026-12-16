/**********************************************************************
Filename: sc_fir8_TB.h
Purpose : Testbench
Author  : goodkook@gmail.com
History : Jul. 2026, First release
***********************************************************************/

#ifndef _SC_fir8_TB_H_
#define _SC_fir8_TB_H_

#include <systemc.h>

#include <stdio.h>
#include <fcntl.h>
#include <sys/stat.h>   // FIFO
#include <unistd.h>

SC_MODULE(sc_fir8_TB)
{
    // from SystemC TB to DUT's input ports
    sc_clock                clk;
    sc_signal<bool>         rst_n;
    sc_signal<bool>         in_valid;
#ifdef IO_8BIT
    sc_signal<sc_uint<8> >  x;
#else
    sc_signal<sc_uint<8> >  x8;
    sc_signal<sc_uint<4> >  x;
#endif
    // from DUT's output ports to SystemC TB
    sc_signal<bool>         out_valid;
#ifdef IO_8BIT
    sc_signal<sc_uint<8> >  y;                      // DUT's Output
#else
    sc_signal<sc_uint<4> >  y;                      // DUT's Output
#endif

    sc_signal<sc_uint<8> >  Ref_X[OUTPUT_LATENCY];  // Reference Input (Latency aligned)
    sc_signal<sc_uint<8> >  Ref_Y[OUTPUT_LATENCY];  // Reference Output
    sc_signal<bool>         Error;                  // Error Flag

    sc_signal<bool>         sc_Stopped;

    // Test utilities
    void Test_Gen();
    void Test_Mon();

    sc_trace_file* fp;  // VCD file

    // FIFO interface to Python
    int fir8_fifo;
    char* szFifo = (char*)"fir8_fifo";

    SC_CTOR(sc_fir8_TB):
        clk("clk", 100, SC_NS, 0.5, 0.0, SC_NS, false)
    {
        SC_THREAD(Test_Gen);
        sensitive << clk;

        SC_THREAD(Test_Mon);
        sensitive << clk;

        sc_Stopped.write(false);

        // WAVE
        fp = sc_create_vcd_trace_file("sc_fir8_TB");
        fp->set_time_unit(100, SC_PS);  // resolution (trace) ps
        sc_trace(fp, clk,       "clk");
        sc_trace(fp, rst_n,     "rst_n");
        sc_trace(fp, in_valid,  "in_valid");
        sc_trace(fp, x,         "x");
#ifndef IO_8BIT
        sc_trace(fp, x8,        "x8");
#endif
        sc_trace(fp, out_valid, "out_valid");
        sc_trace(fp, y,         "y");
        sc_trace(fp, Ref_Y[0],  "Ref_Y");
        sc_trace(fp, Error,     "Error");

        // Connect Python plot via FIFO
        //mkfifo(szFifo, 0666);
        fir8_fifo = open(szFifo, O_WRONLY);
        if(fir8_fifo<0)
        {
            fprintf(stderr,"%s: open error\n", szFifo);
            exit(1);
        }
    }
    
    ~sc_fir8_TB(void)
    {
    }
};

#endif
