/**********************************************************************
Filename: tetris_game_system.h
Purpose : Wrapper for SA-Mode "tetris_game_system"
Author  : goodkook@gmail.com
History : Aug. 2026, First release
***********************************************************************/

#ifndef _tetris_game_system_H_
#define _tetris_game_system_H_

#include <systemc.h>

// Includes for accessing Arduino via serial port
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <termios.h>

SC_MODULE(tetris_game_system)
{
    sc_in<bool>     clk;    // Virtual Clock
    sc_in<bool>     rst_n;
    sc_in<bool>     btn_up;
    sc_in<bool>     btn_down;
    sc_in<bool>     btn_left;
    sc_in<bool>     btn_right;

#define N_TX    1
//#define N_RX    1 // Nothing Receive

// Emulation Transactor -------------------------------
// DUT's input bitmap                DUT's output bitmap
//      +---+-+-+-+-+-+-+                +-+-+-----+-+-+-+
//  [0] |7 6|5|4|3|2|1|0|            [0] |7|6|5 4 3|2|1|0|
//      +---+-+-+-+-+-+-+                +-+-+-----+-+-+-+
//           | | | | | |                  | |   |   | | |
//           | | | | | +---btn_right      | |   |   | | +---pixel_data
//           | | | | +---btn_left         | |   |   | +---v_sync
//           | | | +---btn_down           | |   |   +---game_over
//           | | +---btn_up               | |   +---cleared_lines[2:0]
//           | +---rst_n                  | +---update_score
//           +---clk                      +---clk_o
//

    inline void _EMU_IO_(void)
    {
        uint8_t _Rx_, _Tx_, _txPacket_[N_TX];

        _txPacket_[0] = (uint8_t)(
                        (btn_right.read()?  0x01:0x00) |
                        (btn_left.read()?   0x02:0x00) |
                        (btn_down.read()?   0x04:0x00) |
                        (btn_up.read()?     0x08:0x00) |
                        (rst_n.read()?      0x10:0x00));

        // Send to Emulator
        for (int i=0; i<N_TX; i++)
        {
            _Tx_ = _txPacket_[i];
            while(write(fd, &_Tx_, 1)<=0)  usleep(1);
        }
    }

    void tetris_game_system_thread(void)
    {
        while(true)
        {
            wait(clk.posedge_event());
            _EMU_IO_();
        }
    }

    // Arduino Serial IF
    int fd;                 // Serial port file descriptor
    struct termios options; // Serial port setting

    sc_trace_file* fp;  // VCD file

    SC_CTOR(tetris_game_system): clk("clk")
    {
        SC_THREAD(tetris_game_system_thread);
        sensitive << clk;

        // Establish Contact
        fprintf(stderr, "Opening Serial Port ......");
        // Connecting Arduino DUT -----------------------------------------
        //fd = open("/dev/ttyACM0", O_RDWR | O_NDELAY | O_NOCTTY);
        fd = open("/dev/ttyACM0", O_RDWR | O_NOCTTY);
        if (fd < 0)
        {
            fprintf(stderr, "Fail\n");
            sc_stop();
            return;
        }
        // Set up serial port
        options.c_cflag = B115200 | CS8 | CLOCAL | CREAD;
        options.c_iflag = IGNPAR;
        options.c_oflag = 0;
        options.c_lflag = 0;
        // Apply the settings
        tcflush(fd, TCIFLUSH);
        tcsetattr(fd, TCSANOW, &options);

        fprintf(stderr, "Ok\n");
    }
    
    ~tetris_game_system(void)
    {
    }
};

#endif

