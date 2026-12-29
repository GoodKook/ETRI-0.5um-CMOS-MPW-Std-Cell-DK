//===================================================================
// 0. SPI SERIAL RAM CONTROLLER (Quartus Error 176337 해결 버전)
//===================================================================
module spi_sram_ctrl (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       req,
    input  wire       we,
    input  wire [4:0] row_addr,
    input  wire [9:0] wdata,
    output reg  [9:0] rdata,
    output reg        busy,
    output reg        done,
    output reg        spi_cs_n,
    output reg        spi_sck,
    output reg        spi_mosi,
    input  wire       spi_miso
);

    reg        mode_inited;
    reg [5:0]  bit_cnt;
    reg [9:0]  shift_out;
    reg [4:0]  addr_lat;
    reg        is_write;
    reg [1:0]  phase;

    // 현재 bit_cnt(0..39)에 해당하는 정확한 MOSI 비트 조합 선택
    reg cur_mosi_bit;
    always @(*) begin
        if (!mode_inited) begin
            // WRSR(0x01) + 0x40 = 16'h0140 (bit 7과 bit 9만 1)
            cur_mosi_bit = (bit_cnt == 6'd7) || (bit_cnt == 6'd9);
        end else if (bit_cnt < 6'd8) begin
            // CMD_WRITE(8'h02) vs CMD_READ(8'h03)
            cur_mosi_bit = (bit_cnt == 6'd6) || ((bit_cnt == 6'd7) && !is_write);
        end else if (bit_cnt < 6'd24) begin
            // 16-bit byte_addr = {10'd0, addr_lat[4:0], 1'b0}
            case (bit_cnt)
                6'd18:   cur_mosi_bit = addr_lat[4];
                6'd19:   cur_mosi_bit = addr_lat[3];
                6'd20:   cur_mosi_bit = addr_lat[2];
                6'd21:   cur_mosi_bit = addr_lat[1];
                6'd22:   cur_mosi_bit = addr_lat[0];
                default: cur_mosi_bit = 1'b0;
            endcase
        end else if (bit_cnt < 6'd30) begin
            cur_mosi_bit = 1'b0;
        end else begin
            cur_mosi_bit = shift_out[9];
        end
    end

    // [수정 포인트] shift_out 전용 제어 신호 분리 (제어 신호 개수 최소화)
    wire load_shift  = !(!mode_inited && spi_cs_n) && (!busy && req);
    wire shift_step  = !(!mode_inited && spi_cs_n) && busy && (phase == 2'd3) &&
                       !(!mode_inited && (bit_cnt == 6'd15)) &&
                       !(mode_inited && (bit_cnt == 6'd39)) &&
                       (bit_cnt >= 6'd30);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            shift_out <= 10'd0;
        end else if (load_shift) begin
            shift_out <= wdata;
        end else if (shift_step) begin
            shift_out <= {shift_out[8:0], 1'b0};
        end
    end

    // 기존 메인 FSM (shift_out 관련 할당 제거)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            spi_cs_n    <= 1'b1;
            spi_sck     <= 1'b0;
            spi_mosi    <= 1'b0;
            busy        <= 1'b1;
            done        <= 1'b0;
            mode_inited <= 1'b0;
            bit_cnt     <= 6'd0;
            addr_lat    <= 5'd0;
            rdata       <= 10'd0;
            is_write    <= 1'b0;
            phase       <= 2'd0;
        end else begin
            done <= 1'b0;

            if (!mode_inited && spi_cs_n) begin
                busy     <= 1'b1;
                bit_cnt  <= 6'd0;
                phase    <= 2'd0;
                spi_cs_n <= 1'b0;
                spi_sck  <= 1'b0;
            end else if (!busy) begin
                spi_cs_n <= 1'b1;
                spi_sck  <= 1'b0;
                phase    <= 2'd0;
                if (req) begin
                    busy      <= 1'b1;
                    is_write  <= we;
                    addr_lat  <= row_addr;
                    bit_cnt   <= 6'd0;
                    phase     <= 2'd0;
                    spi_cs_n  <= 1'b0;
                end
            end else begin
                case (phase)
                    2'd0: begin
                        spi_sck  <= 1'b0;
                        spi_mosi <= cur_mosi_bit;
                        phase    <= 2'd1;
                    end
                    2'd1: begin
                        spi_sck <= 1'b1;
                        phase   <= 2'd2;
                    end
                    2'd2: begin
                        spi_sck <= 1'b1;
                        if (mode_inited && !is_write && (bit_cnt >= 6'd30)) begin
                            rdata <= {rdata[8:0], spi_miso};
                        end
                        phase <= 2'd3;
                    end
                    2'd3: begin
                        spi_sck <= 1'b0;
                        phase   <= 2'd0;
                        if (!mode_inited && (bit_cnt == 6'd15)) begin
                            spi_cs_n    <= 1'b1;
                            busy        <= 1'b0;
                            mode_inited <= 1'b1;
                        end else if (mode_inited && (bit_cnt == 6'd39)) begin
                            spi_cs_n <= 1'b1;
                            busy     <= 1'b0;
                            done     <= 1'b1;
                        end else begin
                            bit_cnt <= bit_cnt + 6'd1;
                        end
                    end
                endcase
            end
        end
    end
endmodule
