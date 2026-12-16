/**********************************************************************
Filename: Sfir8.h
Purpose : SDF Timing Co-Simulation Wrapper for Icarus Verilog (VPI)
***********************************************************************/
#ifndef _SFIR8_H_
#define _SFIR8_H_

#include <systemc.h>
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdint.h>

SC_MODULE(Sfir8)
{
    sc_in<bool>         clk;
    sc_in<bool>         rst_n;
    sc_in<bool>         in_valid;
#ifdef IO_8BIT
    sc_in<sc_uint<8> >  x;
    sc_out<sc_uint<8> > y;
#else
    sc_in<sc_uint<4> >  x;
    sc_out<sc_uint<4> > y;
#endif
    sc_out<bool>        out_valid;

    int fd_to_v;
    int fd_from_v;

    void send_and_recv()
    {
        // [bit 10]: clk, [bit 9]: rst_n, [bit 8]: in_valid, [bit 7:0]: x
        uint32_t tx_pkt = ((uint32_t)clk.read()      << 10) |
                          ((uint32_t)rst_n.read()    << 9)  |
                          ((uint32_t)in_valid.read() << 8)  |
                          ((uint32_t)x.read().to_uint() & 0xFF);

        if (write(fd_to_v, &tx_pkt, sizeof(tx_pkt)) != sizeof(tx_pkt)) {
            SC_REPORT_FATAL("SDF_TIMING", "Failed to write to VPI FIFO");
        }

        // [bit 15]: X-state error flag, [bit 8]: out_valid, [bit 7:0]: y
        uint32_t rx_pkt = 0;
        if (read(fd_from_v, &rx_pkt, sizeof(rx_pkt)) != sizeof(rx_pkt)) {
            SC_REPORT_FATAL("SDF_TIMING", "Failed to read from VPI FIFO (VVP terminated?)");
        }

        if (rx_pkt & 0x8000) {
            fprintf(stderr, "\n[SDF_TIMING ERROR] Timing violation ('X' state) detected at %s!\n",
                    sc_time_stamp().to_string().c_str());
        }

        out_valid.write((rx_pkt >> 8) & 0x1);
#ifdef IO_8BIT
        y.write(rx_pkt & 0xFF);
#else
        y.write(rx_pkt & 0x0F);
#endif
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

    SC_CTOR(Sfir8)
    {
        fprintf(stderr, "[Sfir8] Opening FIFOs...\n");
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
        fprintf(stderr, "[Sfir8] FIFOs connected!\n");

        SC_THREAD(cosim_thread);
    }

    ~Sfir8()
    {
        uint32_t end_pkt = 0xFFFFFFFF;
        write(fd_to_v, &end_pkt, sizeof(end_pkt));
        close(fd_to_v);
        close(fd_from_v);
    }
};

#endif
