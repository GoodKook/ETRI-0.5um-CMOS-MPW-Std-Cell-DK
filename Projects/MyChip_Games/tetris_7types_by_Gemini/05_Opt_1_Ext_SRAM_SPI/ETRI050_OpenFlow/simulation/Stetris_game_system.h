/**********************************************************************
Filename: Stetris_game_system.h
Purpose : SDF Timing Co-Simulation Wrapper for Icarus Verilog (VPI)
***********************************************************************/
#ifndef _Stetris_game_system_H_
#define _Stetris_game_system_H_

#include <systemc.h>
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdint.h>

SC_MODULE(Stetris_game_system)
{
    sc_in<bool>         clk;
    sc_in<bool>         rst_n;
    sc_in<bool>         btn_up;
    sc_in<bool>         btn_down;
    sc_in<bool>         btn_left;
    sc_in<bool>         btn_right;

    sc_out<bool>        v_sync;
    sc_out<bool>        pixel_data;
    sc_out<bool>        game_over;
    sc_out<sc_uint<3> > cleared_lines;
    sc_out<bool>        update_score;
    sc_out<bool>        clk_o;

    int fd_to_v;
    int fd_from_v;

    void send_and_recv()
    {
        // Inputs to DUT -----------------------------------------------------
        // Bit[0]: clk
        // Bit[1]: rst_n
        // Bit[2]: btn_up
        // Bit[3]: btn_down
        // Bit[4]: btn_left
        // Bit[5]: btn_right
        uint32_t tx_pkt = ((uint32_t)clk.read()       << 0) |
                          ((uint32_t)rst_n.read()     << 1) |
                          ((uint32_t)btn_up.read()    << 2) |
                          ((uint32_t)btn_down.read()  << 3) |
                          ((uint32_t)btn_left.read()  << 4) |
                          ((uint32_t)btn_right.read() << 5);

        if (write(fd_to_v, &tx_pkt, sizeof(tx_pkt)) != sizeof(tx_pkt)) {
            SC_REPORT_FATAL("SDF_TIMING", "Failed to write to VPI FIFO");
        }

        // Outputs from DUT --------------------------------------------------
        // Bit[0]: v_sync
        // Bit[1]: pixel_data
        // Bit[2]: game_over
        // Bit[3]: cleared_lines[0]
        // Bit[4]: cleared_lines[1]
        // Bit[5]: cleared_lines[2]
        // Bit[6]: update_score
        // Bit[7]: clk_o
        uint32_t rx_pkt = 0;
        if (read(fd_from_v, &rx_pkt, sizeof(rx_pkt)) != sizeof(rx_pkt)) {
            SC_REPORT_FATAL("SDF_TIMING", "Failed to read from VPI FIFO (VVP terminated?)");
        }

        if (rx_pkt & 0x8000) {
            fprintf(stderr, "\n[SDF_TIMING ERROR] Timing violation ('X' state) detected at %s!\n",
                    sc_time_stamp().to_string().c_str());
        }

        v_sync.write(       (rx_pkt >> 0) & 0x1);
        pixel_data.write(   (rx_pkt >> 1) & 0x1);
        game_over.write(    (rx_pkt >> 2) & 0x1);
        cleared_lines.write((rx_pkt >> 3) & 0x7);   // 3-Bits
        update_score.write( (rx_pkt >> 6) & 0x1);
        clk_o.write(        (rx_pkt >> 7) & 0x1);
    }

    void cosim_thread()
    {
        // 0ns + 1ns 지점까지 대기 (Test_Gen의 초기값 세팅 완료 후 VPI 초기 패킷과 1:1 매칭)
        wait(1, SC_NS);

        while (true)
        {
            send_and_recv();
            // 정확히 50ns(반주기)마다 실행하여 VPI의 50,000ps 타이머와 100% 동기화
            wait(50, SC_NS);
        }
    }

    SC_CTOR(Stetris_game_system)
    {
        fprintf(stderr, "[Stetris_game_system] Opening FIFOs...\n");
        fd_to_v = open("fifo_sc2v", O_WRONLY);
        if (fd_to_v < 0) {
            perror("open fifo_sc2v");
            exit(1);
        }
        fd_from_v = open("fifo_v2sc", O_RDONLY);
        if (fd_from_v < 0) {
            perror("open fifo_v2sc");
            exit(1);
        }
        fprintf(stderr, "[Stetris_game_system] FIFOs connected!\n");

        SC_THREAD(cosim_thread);
    }

    ~Stetris_game_system()
    {
        uint32_t end_pkt = 0xFFFFFFFF;
        write(fd_to_v, &end_pkt, sizeof(end_pkt));
        close(fd_to_v);
        close(fd_from_v);
    }
};

#endif
