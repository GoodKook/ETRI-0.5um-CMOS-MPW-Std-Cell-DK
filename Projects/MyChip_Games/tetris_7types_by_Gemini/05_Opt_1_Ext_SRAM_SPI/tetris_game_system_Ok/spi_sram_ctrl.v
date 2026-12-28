//===================================================================
// 0. SPI SERIAL RAM CONTROLLER (4-Phase Mode 0 + 상용 칩 WRSR 초기화)
// - 에뮬레이션 슬레이브(spi_sram_slave) 및 실물 23LC512/23K256 100% 공통 호환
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

    localparam CMD_WRSR  = 8'h01; // Write Status Register
    localparam MODE_SEQ  = 8'h40; // Sequential Mode 설정값
    localparam CMD_READ  = 8'h03;
    localparam CMD_WRITE = 8'h02;

    reg        mode_inited;
    reg        is_init_tx;
    reg [5:0]  bit_cnt;
    reg [39:0] shift_out;
    reg [15:0] shift_in;
    reg        is_write;
    reg [1:0]  phase;

    wire [15:0] byte_addr = {10'd0, row_addr, 1'b0};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            spi_cs_n    <= 1'b1;
            spi_sck     <= 1'b0;
            spi_mosi    <= 1'b0;
            busy        <= 1'b1; // 리셋 직후 WRSR 초기화 완료 전까지 버스 점유
            done        <= 1'b0;
            mode_inited <= 1'b0;
            is_init_tx  <= 1'b0;
            bit_cnt     <= 6'd0;
            shift_out   <= 40'd0;
            shift_in    <= 16'd0;
            rdata       <= 10'd0;
            is_write    <= 1'b0;
            phase       <= 2'd0;
        end else begin
            done <= 1'b0;

            if (!mode_inited && !is_init_tx) begin
                // 전원/리셋 해제 직후 1회: WRSR(0x01) + 0x40 전송 (16 SCK)
                busy       <= 1'b1;
                is_init_tx <= 1'b1;
                bit_cnt    <= 6'd0;
                phase      <= 2'd0;
                spi_cs_n   <= 1'b0;
                spi_sck    <= 1'b0;
                shift_out  <= {CMD_WRSR, MODE_SEQ, 24'd0};
                spi_mosi   <= CMD_WRSR[7];
            end else if (!busy) begin
                spi_cs_n <= 1'b1;
                spi_sck  <= 1'b0;
                phase    <= 2'd0;
                if (req) begin
                    busy      <= 1'b1;
                    is_init_tx<= 1'b0;
                    is_write  <= we;
                    bit_cnt   <= 6'd0;
                    phase     <= 2'd0;
                    spi_cs_n  <= 1'b0;
                    shift_out <= { (we ? CMD_WRITE : CMD_READ), byte_addr, {6'd0, wdata} };
                    spi_mosi  <= (we ? CMD_WRITE[7] : CMD_READ[7]);
                end
            end else begin
                case (phase)
                    2'd0: begin
                        spi_sck <= 1'b0;
                        phase   <= 2'd1;
                    end
                    2'd1: begin
                        spi_sck <= 1'b1;
                        phase   <= 2'd2;
                    end
                    2'd2: begin
                        spi_sck <= 1'b1;
                        if (!is_init_tx && !is_write && (bit_cnt >= 6'd24)) begin
                            shift_in <= {shift_in[14:0], spi_miso};
                        end
                        phase <= 2'd3;
                    end
                    2'd3: begin
                        spi_sck <= 1'b0;
                        phase   <= 2'd0;
                        if (is_init_tx && (bit_cnt == 6'd15)) begin
                            spi_cs_n    <= 1'b1;
                            busy        <= 1'b0;
                            mode_inited <= 1'b1;
                            is_init_tx  <= 1'b0;
                        end else if (!is_init_tx && (bit_cnt == 6'd39)) begin
                            spi_cs_n <= 1'b1;
                            busy     <= 1'b0;
                            done     <= 1'b1;
                            if (!is_write) begin
                                rdata <= shift_in[9:0];
                            end
                        end else begin
                            bit_cnt   <= bit_cnt + 6'd1;
                            shift_out <= {shift_out[38:0], 1'b0};
                            spi_mosi  <= shift_out[38];
                        end
                    end
                endcase
            end
        end
    end
endmodule
