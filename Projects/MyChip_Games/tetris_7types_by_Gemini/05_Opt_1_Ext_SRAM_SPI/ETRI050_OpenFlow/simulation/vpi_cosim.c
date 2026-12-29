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

// Handle for Verilog DUT's input ports
static vpiHandle h_clk;
static vpiHandle h_rst_n;
static vpiHandle h_btn_up;
static vpiHandle h_btn_down;
static vpiHandle h_btn_left;
static vpiHandle h_btn_right;
// Handle for Verilog DUT's output ports
static vpiHandle h_v_sync;
static vpiHandle h_pixel_data;
static vpiHandle h_game_over;
static vpiHandle h_cleared_lines;
static vpiHandle h_update_score;
static vpiHandle h_clk_o;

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

    uint32_t v_sync        = get_net_val_and_check_x(h_v_sync, &has_x);
    uint32_t pixel_data    = get_net_val_and_check_x(h_pixel_data, &has_x);
    uint32_t game_over     = get_net_val_and_check_x(h_game_over, &has_x);
    uint32_t cleared_lines = get_net_val_and_check_x(h_cleared_lines, &has_x);
    uint32_t update_score  = get_net_val_and_check_x(h_update_score, &has_x);
    uint32_t clk_o         = get_net_val_and_check_x(h_clk_o, &has_x);

    // Verilog DUT's Output Ports --------------------------------------------------
    // Bit[0]: v_sync
    // Bit[1]: pixel_data
    // Bit[2]: game_over
    // Bit[3]: cleared_lines[0]
    // Bit[4]: cleared_lines[1]
    // Bit[5]: cleared_lines[2]
    // Bit[6]: update_score
    // Bit[7]: clk_o
    uint32_t rx_pkt = ((has_x ? 1U : 0U)      << 15)|
                      ((v_sync        & 0x1)  << 0) |
                      ((pixel_data    & 0x1)  << 1) |
                      ((game_over     & 0x1)  << 2) |
                      ((cleared_lines & 0x7)  << 3) |
                      ((update_score  & 0x1)  << 6) |
                      ((clk_o         & 0x1)  << 7);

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

    // Verilog DUT's Input Ports --------------------------------------------------
    // Bit[0]: clk
    // Bit[1]: rst_n
    // Bit[2]: btn_up
    // Bit[3]: btn_down
    // Bit[4]: btn_left
    // Bit[5]: btn_right
    set_net_val_delayed(h_clk,       (tx_pkt >> 0) & 0x1, 0);   // It's Clock! No-Delay
    set_net_val_delayed(h_rst_n,     (tx_pkt >> 1) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_btn_up,    (tx_pkt >> 2) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_btn_down,  (tx_pkt >> 3) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_btn_left,  (tx_pkt >> 4) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_btn_right, (tx_pkt >> 5) & 0x1, INPUT_DELAY);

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

    // Verilog DUT's Input Ports --------------------------------------------------
    h_clk           = vpi_scan(arg_iter);
    h_rst_n         = vpi_scan(arg_iter);
    h_btn_up        = vpi_scan(arg_iter);
    h_btn_down      = vpi_scan(arg_iter);
    h_btn_left      = vpi_scan(arg_iter);
    h_btn_right     = vpi_scan(arg_iter);
    // Verilog DUT's output Ports --------------------------------------------------
    h_v_sync        = vpi_scan(arg_iter);
    h_pixel_data    = vpi_scan(arg_iter);
    h_game_over     = vpi_scan(arg_iter);
    h_cleared_lines = vpi_scan(arg_iter);
    h_update_score  = vpi_scan(arg_iter);
    h_clk_o         = vpi_scan(arg_iter);
    vpi_free_object(arg_iter);

    fd_from_sc = open("fifo_sc2v", O_RDONLY);
    if (fd_from_sc < 0) { perror("VPI open fifo_sc2v"); vpi_control(vpiFinish, 1); return 0; }

    fd_to_sc = open("fifo_v2sc", O_WRONLY);
    if (fd_to_sc < 0) { perror("VPI open fifo_v2sc"); vpi_control(vpiFinish, 1); return 0; }

    uint32_t tx_pkt = 0;
    if (read(fd_from_sc, &tx_pkt, sizeof(tx_pkt)) == sizeof(tx_pkt)) {
        set_net_val_delayed(h_clk,       (tx_pkt >> 0) & 0x1, 0);
        set_net_val_delayed(h_rst_n,     (tx_pkt >> 1) & 0x1, 0);
        set_net_val_delayed(h_btn_up,    (tx_pkt >> 2) & 0x1, 0);
        set_net_val_delayed(h_btn_down,  (tx_pkt >> 3) & 0x1, 0);
        set_net_val_delayed(h_btn_left,  (tx_pkt >> 4) & 0x1, 0);
        set_net_val_delayed(h_btn_right, (tx_pkt >> 5) & 0x1, 0);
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
