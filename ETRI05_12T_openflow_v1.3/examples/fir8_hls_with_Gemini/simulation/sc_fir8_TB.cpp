/*******************************************************************************
Autor: GoodKook, goodkook@gmail.com
Associated Filename: sc_fir8_TB.cpp
Purpose: Testbench
Revision History: Aprr. 2025
*******************************************************************************/
#include "sc_fir8_TB.h"

// Noisy Inputs --------------------------------------------------
#include <stdio.h>
#include <fcntl.h>
#include <stdlib.h>
#include <time.h>
#include <math.h>
#include <unistd.h>

#include "cnoise.h"
#include "fir8.h"

#define F_SAMPLE        4800

//------------------------------------------------------------------------------
#define AMPLITUDE       255.0
#define NOISE_RANGE     AMPLITUDE/5.0

data_t gen_signal(int level_denom, int freq, int t, int phase_shift)
{
    return((data_t)
        ((AMPLITUDE/(float)level_denom) * (cos((2.0 * M_PI/F_SAMPLE) * (float)freq * (float)t + (2.0 * M_PI/360.0 * (float)phase_shift)) + 1.0)));
}
//------------------------------------------------------------------------------

//
// Cycle-Accurate Test Generator
//
void sc_fir8_TB::Test_Gen()
{
    //--------------------------------------------------------------------------
    double Xin[F_SAMPLE];

    srand(time(NULL));
    cnoise_generate_colored_noise_uniform( Xin, F_SAMPLE, 0, NOISE_RANGE );
    // Alpha=0(White Noise), range=+/-NOISE_RANGE
    //--------------------------------------------------------------------------
    data_t  _x;
    data_t  _y;
    int     t = 0;
    //--------------------------------------------------------------------------

    rst_n.write(false);
    wait(clk.posedge_event());
    wait(clk.posedge_event());
    wait(clk.posedge_event());

    rst_n.write(true);

    while(true)
    {
        wait(clk.posedge_event());

        // Handshake------------------------------------------------------
        if (!out_valid.read())
        {
            in_valid.write(true);

            _x =  (data_t)(Xin[t]+NOISE_RANGE)
                + gen_signal( 16,   51, t, 10)
                + gen_signal(  8,  700, t, 30)
                + gen_signal(  4, 1900, t, 50)
                + gen_signal(  4, 2100, t, 70);
#ifdef IO_8BIT
            x.write(_x);    // to DUT
#else
            x8.write(_x);
            x.write((sc_uint<4>)(_x>>4));     // to DUT (MSB)
            wait(clk.posedge_event());
            in_valid.write(false);
            x.write((sc_uint<4>)_x & 0x0F); // to DUT (LSB)
#endif

            //----------------------------------------------------------
            // Reference Input & Output Generation
            fir8(&_y, _x);      // C-Model
            for (int i=0; i<OUTPUT_LATENCY-1; i++) {
                Ref_X[i].write(Ref_X[i+1].read());
                Ref_Y[i].write(Ref_Y[i+1].read());
            }
            Ref_X[OUTPUT_LATENCY-1].write(_x);    // 출력과 동기화된 입력 저장
            Ref_Y[OUTPUT_LATENCY-1].write(_y);    // to Monitor
            //----------------------------------------------------------

            t++;
            if (t>=F_SAMPLE)    t = 0;

            // Wait for the output to be valid before sending the next input
            do {
                wait(clk.posedge_event());
                in_valid.write(false);
            } while(!out_valid.read());
#ifndef IO_8BIT
            wait(clk.posedge_event());
#endif
        }
    }
}

//
// Cycle-Accurate Output Monitor
//
void sc_fir8_TB::Test_Mon()
{
    unsigned short  _x;
    unsigned short  _y, _Ref_y;

    bool    bError = false;
    int     test_count = 0;
    int     warmup_count = 0;

    Error.write(false);

    while(true)
    {
        wait(clk.posedge_event());

        if (out_valid.read())
        {
#ifdef IO_8BIT
            _y      = (unsigned short)(y.read().to_uint());
#else
            _y      = (unsigned short)(y.read().to_uint());
            wait(clk.posedge_event());
            _y      = (_y<<4)|(unsigned short)(y.read().to_uint());
#endif
            _x      = (unsigned short)(Ref_X[0].read().to_uint());
            _Ref_y  = (unsigned short)(Ref_Y[0].read().to_uint());

            // 파이프라인이 완전히 채워지기 전(초기 OUTPUT_LATENCY 샘플)은 비교 및 DFT 전송에서 제외
            if (warmup_count < OUTPUT_LATENCY+8)
            {
                warmup_count++;
                continue;
            }

            if (_y != _Ref_y)
            {
                bError = true;
                Error.write(true);
                fprintf(stderr,"\nError: x=%3d, RTL_y=%3d, Ref_y=%3d, test_count=%4d ******", _x, _y, _Ref_y, test_count);
            }
            else
            {
                Error.write(false);
                fprintf(stderr,"\nPass : x=%3d, RTL_y=%3d, Ref_y=%3d, test_count=%4d", _x, _y, _Ref_y, test_count);
            }

            // Write FIFO to python visualizer (6 bytes atomic write)
            unsigned short pkt[3] = { _x, _y, _Ref_y };
            if (write(fir8_fifo, pkt, sizeof(pkt)) != sizeof(pkt))
            {
                perror("write fir8_fifo");
            }

            test_count++;
            if (test_count >= F_SAMPLE)
            {
                fprintf(stderr,"\nTest Completed %s..............\n", bError ? "with Errors" : "Successfully");
                break;
            }
        }
    }

    close(fir8_fifo);
    unlink(szFifo);

    sc_stop();
}
