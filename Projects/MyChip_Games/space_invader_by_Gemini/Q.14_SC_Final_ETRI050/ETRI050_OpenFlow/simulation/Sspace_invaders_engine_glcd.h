/**********************************************************************
Filename: Sspace_invaders_engine_glcd.h
Purpose : SDF Timing Co-Simulation Wrapper for Icarus Verilog (VPI)
***********************************************************************/
#ifndef _Sspace_invaders_engine_glcd_H_
#define _Sspace_invaders_engine_glcd_H_

#include <systemc.h>
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdint.h>

SC_MODULE(Sspace_invaders_engine_glcd)
{
    sc_in<bool>         clk;
    sc_in<bool>         rst_n;
    sc_in<bool>         btn_left;
    sc_in<bool>         btn_right;
    sc_in<bool>         btn_fire;

    sc_out<bool>        clk_o;
    sc_out<bool>        v_sync;
    sc_out<bool>        lcd_data;

    int fd_to_v;
    int fd_from_v;

    void send_and_recv()
    {
        // Inputs to DUT -----------------------------------------------------
        // [bit 4]: clk
        // [bit 3]: rst_n
        // [bit 2]: btn_left
        // [bit 1]: btn_right
        // [bit 0]: btn_fire
        uint32_t tx_pkt = ((uint32_t)clk.read()       << 4) |
                          ((uint32_t)rst_n.read()     << 3) |
                          ((uint32_t)btn_left.read()  << 2) |
                          ((uint32_t)btn_right.read() << 1) |
                          ((uint32_t)btn_fire.read()  << 0);

        if (write(fd_to_v, &tx_pkt, sizeof(tx_pkt)) != sizeof(tx_pkt)) {
            SC_REPORT_FATAL("SDF_TIMING", "Failed to write to VPI FIFO");
        }

        // Outputs from DUT --------------------------------------------------
        // [bit 15]: X-state error flag
        // [bit 2]: clk_o
        // [bit 1]: v_sync
        // [bit 0]: lcd_data
        uint32_t rx_pkt = 0;
        if (read(fd_from_v, &rx_pkt, sizeof(rx_pkt)) != sizeof(rx_pkt)) {
            SC_REPORT_FATAL("SDF_TIMING", "Failed to read from VPI FIFO (VVP terminated?)");
        }

        if (rx_pkt & 0x8000) {
            fprintf(stderr, "\n[SDF_TIMING ERROR] Timing violation ('X' state) detected at %s!\n",
                    sc_time_stamp().to_string().c_str());
        }

        clk_o.write(   (rx_pkt >> 2) & 0x1);
        v_sync.write(  (rx_pkt >> 1) & 0x1);
        lcd_data.write((rx_pkt >> 0) & 0x1);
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

    SC_CTOR(Sspace_invaders_engine_glcd)
    {
        fprintf(stderr, "[Sspace_invaders_engine_glcd] Opening FIFOs...\n");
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
        fprintf(stderr, "[Sspace_invaders_engine_glcd] FIFOs connected!\n");

        SC_THREAD(cosim_thread);
    }

    ~Sspace_invaders_engine_glcd()
    {
        uint32_t end_pkt = 0xFFFFFFFF;
        write(fd_to_v, &end_pkt, sizeof(end_pkt));
        close(fd_to_v);
        close(fd_from_v);
    }
};

#endif
