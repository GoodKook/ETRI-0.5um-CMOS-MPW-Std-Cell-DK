/**********************************************************************
Filename: vpi_cosim.c
Purpose : VPI Co-Simulation Bridge between SystemC and Icarus Verilog
***********************************************************************/
#include <vpi_user.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>

static int fd_from_sc = -1;
static int fd_to_sc   = -1;

static vpiHandle h_clk, h_rst_n, h_in_valid, h_x, h_out_valid, h_y;

static void set_net_val_delayed(vpiHandle h, uint32_t val, uint32_t delay_ps) {
    s_vpi_value v;
    v.format = vpiIntVal;
    v.value.integer = (PLI_INT32)val;

    if (delay_ps == 0) {
        vpi_put_value(h, &v, NULL, vpiNoDelay);
    } else {
        s_vpi_time t;
        t.type = vpiSimTime;
        t.high = 0;
        t.low  = delay_ps;
        vpi_put_value(h, &v, &t, vpiTransportDelay);
    }
}

static uint32_t get_net_val_and_check_x(vpiHandle h, int *has_x) {
    s_vpi_value v;
    v.format = vpiBinStrVal;
    vpi_get_value(h, &v);

    uint32_t res = 0;
    const char *str = v.value.str;
    for (int i = 0; str[i] != '\0'; i++) {
        res <<= 1;
        if (str[i] == '1') {
            res |= 1;
        } else if (str[i] != '0') {
            *has_x = 1;
        }
    }
    return res;
}

static void send_output_to_sc(void) {
    int has_x = 0;
    uint32_t out_v = get_net_val_and_check_x(h_out_valid, &has_x);
    uint32_t y_val = get_net_val_and_check_x(h_y, &has_x);

    uint32_t rx_pkt = ((has_x ? 1U : 0U) << 15) |
                      ((out_v & 0x1) << 8)      |
                      (y_val & 0xFF);

    if (write(fd_to_sc, &rx_pkt, sizeof(rx_pkt)) != sizeof(rx_pkt)) {
        vpi_control(vpiFinish, 1);
    }
}

static PLI_INT32 step_cb(p_cb_data cb_data) {
    uint32_t tx_pkt = 0;
    if (read(fd_from_sc, &tx_pkt, sizeof(tx_pkt)) != sizeof(tx_pkt) || tx_pkt == 0xFFFFFFFF) {
        close(fd_from_sc);
        close(fd_to_sc);
        vpi_control(vpiFinish, 0);

        unlink("fifo_sc2v");
        unlink("fifo_v2sc");

        return 0;
    }

    send_output_to_sc();

    set_net_val_delayed(h_clk,      (tx_pkt >> 10) & 0x1, 0);
    set_net_val_delayed(h_rst_n,    (tx_pkt >> 9)  & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_in_valid, (tx_pkt >> 8)  & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_x,        tx_pkt & 0xFF,        INPUT_DELAY);

    s_vpi_time time_s;
    time_s.type = vpiSimTime;
    time_s.high = 0;
    time_s.low  = 50000;

    s_cb_data next_cb;
    memset(&next_cb, 0, sizeof(next_cb));
    next_cb.reason = cbAfterDelay;
    next_cb.cb_rtn = step_cb;
    next_cb.time   = &time_s;
    vpi_register_cb(&next_cb);

    return 0;
}

static PLI_INT32 vpi_cosim_start_calltf(PLI_BYTE8 *user_data) {
    vpiHandle systf_h = vpi_handle(vpiSysTfCall, NULL);
    vpiHandle arg_iter = vpi_iterate(vpiArgument, systf_h);

    h_clk       = vpi_scan(arg_iter);
    h_rst_n     = vpi_scan(arg_iter);
    h_in_valid  = vpi_scan(arg_iter);
    h_x         = vpi_scan(arg_iter);
    h_out_valid = vpi_scan(arg_iter);
    h_y         = vpi_scan(arg_iter);
    vpi_free_object(arg_iter);

    fd_from_sc = open("fifo_sc2v", O_RDONLY);
    if (fd_from_sc < 0) { perror("VPI open fifo_sc2v"); vpi_control(vpiFinish, 1); return 0; }

    fd_to_sc = open("fifo_v2sc", O_WRONLY);
    if (fd_to_sc < 0) { perror("VPI open fifo_v2sc"); vpi_control(vpiFinish, 1); return 0; }

    uint32_t tx_pkt = 0;
    if (read(fd_from_sc, &tx_pkt, sizeof(tx_pkt)) == sizeof(tx_pkt)) {
        set_net_val_delayed(h_clk,      (tx_pkt >> 10) & 0x1, 0);
        set_net_val_delayed(h_rst_n,    (tx_pkt >> 9)  & 0x1, 0);
        set_net_val_delayed(h_in_valid, (tx_pkt >> 8)  & 0x1, 0);
        set_net_val_delayed(h_x,        tx_pkt & 0xFF,        0);
    }

    uint32_t init_rx = 0;
    write(fd_to_sc, &init_rx, sizeof(init_rx));

    s_vpi_time time_s;
    time_s.type = vpiSimTime;
    time_s.high = 0;
    time_s.low  = 50000;

    s_cb_data cb;
    memset(&cb, 0, sizeof(cb));
    cb.reason = cbAfterDelay;
    cb.cb_rtn = step_cb;
    cb.time   = &time_s;
    vpi_register_cb(&cb);

    return 0;
}

void register_cosim_systf(void) {
    s_vpi_systf_data tf_data;
    memset(&tf_data, 0, sizeof(tf_data));
    tf_data.type      = vpiSysTask;
    tf_data.tfname    = "$vpi_cosim_start";
    tf_data.calltf    = vpi_cosim_start_calltf;
    tf_data.compiletf = NULL;
    tf_data.sizetf    = NULL;
    tf_data.user_data = NULL;
    vpi_register_systf(&tf_data);
}

void (*vlog_startup_routines[])(void) = {
    register_cosim_systf,
    0
};
