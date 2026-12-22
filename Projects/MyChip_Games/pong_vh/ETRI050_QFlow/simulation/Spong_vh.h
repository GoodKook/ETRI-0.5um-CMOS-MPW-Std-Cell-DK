/**********************************************************************
Filename: Spong_vh.h
Purpose : SDF Timing Co-Simulation Wrapper for Icarus Verilog (VPI)
***********************************************************************/
#ifndef _Spong_vh_H_
#define _Spong_vh_H_

#include <systemc.h>
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdint.h>

SC_MODULE(Spong_vh)
{
    sc_in<bool>         clk;
    sc_in<bool>         reset;
    sc_in<bool>         btn_up;
    sc_in<bool>         btn_down;
    sc_in<bool>         btn_left;
    sc_in<bool>         btn_right;
    sc_in<bool>         game_new;

    sc_out<bool>        v_sync;
    sc_out<bool>        pixel;
    sc_out<bool>        p_tick;
    sc_out<bool>        game_over;
   
    int fd_to_v;
    int fd_from_v;

    void send_and_recv()
    {
        // Inputs to DUT -----------------------------------------------------
        // [bit 6]: clk
        // [bit 5]: reset
        // [bit 4]: btn_up
        // [bit 3]: brn_down
        // [bit 2]: btn_left
        // [bit 1]: brn_right
        // [bit 0]: game_new
        uint32_t tx_pkt = ((uint32_t)clk.read()         << 6) |
                          ((uint32_t)reset.read()       << 5) |
                          ((uint32_t)btn_up.read()      << 4) |
                          ((uint32_t)btn_down.read()    << 3) |
                          ((uint32_t)btn_left.read()    << 2) |
                          ((uint32_t)btn_right.read()   << 1) |
                          ((uint32_t)game_new.read()    << 0);

        if (write(fd_to_v, &tx_pkt, sizeof(tx_pkt)) != sizeof(tx_pkt)) {
            SC_REPORT_FATAL("SDF_TIMING", "Failed to write to VPI FIFO");
        }

        // Outputs from DUT --------------------------------------------------
        // [bit 3]: v_sync
        // [bit 2]: pixel
        // [bit 1]: p_tick
        // [bit 0]: game_over
        uint32_t rx_pkt = 0;
        if (read(fd_from_v, &rx_pkt, sizeof(rx_pkt)) != sizeof(rx_pkt)) {
            SC_REPORT_FATAL("SDF_TIMING", "Failed to read from VPI FIFO (VVP terminated?)");
        }

        if (rx_pkt & 0x8000) {
            fprintf(stderr, "\n[SDF_TIMING ERROR] Timing violation ('X' state) detected at %s!\n",
                    sc_time_stamp().to_string().c_str());
        }

        v_sync.write(       (rx_pkt >> 3) & 0x1);
        pixel.write(        (rx_pkt >> 2) & 0x1);
        p_tick.write(       (rx_pkt >> 1) & 0x1);
        game_over.write(    (rx_pkt >> 0) & 0x1);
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

    SC_CTOR(Spong_vh)
    {
        fprintf(stderr, "[Spong_vh] Opening FIFOs...\n");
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
        fprintf(stderr, "[Spong_vh] FIFOs connected!\n");

        SC_THREAD(cosim_thread);
    }

    ~Spong_vh()
    {
        uint32_t end_pkt = 0xFFFFFFFF;
        write(fd_to_v, &end_pkt, sizeof(end_pkt));
        close(fd_to_v);
        close(fd_from_v);
    }
};

#endif
