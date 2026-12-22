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
static vpiHandle h_reset;
static vpiHandle h_btn_up;
static vpiHandle h_btn_down;
static vpiHandle h_btn_left;
static vpiHandle h_btn_right;
static vpiHandle h_game_new;
// Handle for Verilog DUT's output ports
static vpiHandle h_v_sync;
static vpiHandle h_pixel;
static vpiHandle h_p_tick;
static vpiHandle h_game_over;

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
    uint32_t pixel         = get_net_val_and_check_x(h_pixel, &has_x);
    uint32_t p_tick        = get_net_val_and_check_x(h_p_tick, &has_x);
    uint32_t game_over     = get_net_val_and_check_x(h_game_over, &has_x);

    // Verilog DUT's Output Ports --------------------------------------------------
    // [bit 3]: v_sync
    // [bit 2]: pixel
    // [bit 1]: p_tick
    // [bit 0]: game_over
    uint32_t rx_pkt = ((has_x ? 1U : 0U)      << 15)|
                      ((v_sync        & 0x1)  << 3) |
                      ((pixel         & 0x1)  << 2) |
                      ((p_tick        & 0x1)  << 1) |
                      ((game_over     & 0x1)  << 0);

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
    // [bit 6]: clk
    // [bit 5]: reset
    // [bit 4]: btn_up
    // [bit 3]: brn_down
    // [bit 2]: btn_left
    // [bit 1]: brn_right
    // [bit 0]: game_new
    set_net_val_delayed(h_clk,       (tx_pkt >> 6) & 0x1, 0);   // It's Clock! No-Delay
    set_net_val_delayed(h_reset,     (tx_pkt >> 5) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_btn_up,    (tx_pkt >> 4) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_btn_down,  (tx_pkt >> 3) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_btn_left,  (tx_pkt >> 2) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_btn_right, (tx_pkt >> 1) & 0x1, INPUT_DELAY);
    set_net_val_delayed(h_game_new,  (tx_pkt >> 0) & 0x1, INPUT_DELAY);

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

    h_clk            = vpi_scan(arg_iter);
    h_reset          = vpi_scan(arg_iter);
    h_btn_up         = vpi_scan(arg_iter);
    h_btn_down       = vpi_scan(arg_iter);
    h_btn_left       = vpi_scan(arg_iter);
    h_btn_right      = vpi_scan(arg_iter);
    h_game_new       = vpi_scan(arg_iter);
    h_v_sync         = vpi_scan(arg_iter);
    h_pixel          = vpi_scan(arg_iter);
    h_p_tick         = vpi_scan(arg_iter);
    h_game_over      = vpi_scan(arg_iter);
    h_game_complete  = vpi_scan(arg_iter);
    vpi_free_object(arg_iter);

    fd_from_sc = open("fifo_sc2v", O_RDONLY);
    if (fd_from_sc < 0) { perror("VPI open fifo_sc2v"); vpi_control(vpiFinish, 1); return 0; }

    fd_to_sc = open("fifo_v2sc", O_WRONLY);
    if (fd_to_sc < 0) { perror("VPI open fifo_v2sc"); vpi_control(vpiFinish, 1); return 0; }

    uint32_t tx_pkt = 0;
    if (read(fd_from_sc, &tx_pkt, sizeof(tx_pkt)) == sizeof(tx_pkt)) {
        set_net_val_delayed(h_clk,       (tx_pkt >> 6) & 0x1, 0);
        set_net_val_delayed(h_reset,     (tx_pkt >> 5) & 0x1, 0);
        set_net_val_delayed(h_btn_up,    (tx_pkt >> 4) & 0x1, 0);
        set_net_val_delayed(h_btn_down,  (tx_pkt >> 3) & 0x1, 0);
        set_net_val_delayed(h_btn_left,  (tx_pkt >> 2) & 0x1, 0);
        set_net_val_delayed(h_btn_right, (tx_pkt >> 1) & 0x1, 0);
        set_net_val_delayed(h_game_new,  (tx_pkt >> 0) & 0x1, 0);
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
