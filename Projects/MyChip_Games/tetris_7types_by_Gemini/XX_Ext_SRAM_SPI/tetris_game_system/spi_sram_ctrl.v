// ====================================================================
// 1. SPI SERIAL RAM CONTROLLER (ETRI 0.5um MPW 초경량 최적화판)
// - 최적화 1: shift_out 16-bit 구간별 동적 리로드 (24-FF 절감)
// - 최적화 2: addr_lat / wdata_lat / rdata 중복 래치 제거 (25-FF 절감)
// - 최적화 3: shift_in 10-bit 유효 폭 축소 (6-FF 절감)
// ====================================================================
module spi_sram_ctrl (
    input  wire        clk,
    input  wire        rst_n,

    // 내부 버스 인터페이스 (트랜잭션 완료까지 row_addr, wdata 유지)
    input  wire        req,
    input  wire        we,
    input  wire [4:0]  row_addr,
    input  wire [9:0]  wdata,
    output wire [9:0]  rdata,
    output reg         busy,
    output reg         done,

    // 외부 SPI 시리얼 RAM 핀 (4핀)
    output reg         spi_cs_n,
    output reg         spi_sck,
    output reg         spi_mosi,
    input  wire        spi_miso
);

    localparam CMD_READ  = 8'h03;
    localparam CMD_WRITE = 8'h02;

    reg [5:0]  bit_cnt;
    reg [15:0] shift_out;
    reg [9:0]  shift_in;
    reg        is_write;
    reg [1:0]  cs_high_cnt;
    reg        cs_setup;

    // done 펄스 시점의 shift_in을 출력 래치 없이 직결
    assign rdata = shift_in;

    wire [15:0] byte_addr = {10'd0, row_addr, 1'b0};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            spi_cs_n    <= 1'b1;
            spi_sck     <= 1'b0;
            spi_mosi    <= 1'b0;
            busy        <= 1'b0;
            done        <= 1'b0;
            bit_cnt     <= 6'd0;
            shift_out   <= 16'd0;
            shift_in    <= 10'd0;
            is_write    <= 1'b0;
            cs_high_cnt <= 2'd3;
            cs_setup    <= 1'b0;
        end else begin
            done <= 1'b0;

            if (!busy) begin
                spi_cs_n <= 1'b1;
                spi_sck  <= 1'b0;
                cs_setup <= 1'b0;
                if (cs_high_cnt < 2'd3) begin
                    cs_high_cnt <= cs_high_cnt + 2'd1;
                end else if (req) begin
                    busy        <= 1'b1;
                    is_write    <= we;
                    bit_cnt     <= 6'd0;
                    cs_high_cnt <= 2'd0;
                    cs_setup    <= 1'b1;
                    spi_cs_n    <= 1'b0;
                    shift_out   <= { (we ? CMD_WRITE : CMD_READ), 8'd0 };
                    spi_mosi    <= (we ? CMD_WRITE[3'd7] : CMD_READ[3'd7]);
                end
            end else if (cs_setup) begin
                cs_setup <= 1'b0;
                spi_sck  <= 1'b0;
            end else begin
                if (spi_sck == 1'b0) begin
                    spi_sck <= 1'b1;
                    if (bit_cnt >= 6'd30) begin
                        shift_in <= {shift_in[8:0], spi_miso};
                    end
                end else begin
                    spi_sck <= 1'b0;
                    if (bit_cnt == 6'd39) begin
                        busy        <= 1'b0;
                        done        <= 1'b1;
                        spi_cs_n    <= 1'b1;
                        cs_high_cnt <= 2'd0;
                    end else begin
                        bit_cnt <= bit_cnt + 6'd1;
                        if (bit_cnt == 6'd7) begin
                            shift_out <= byte_addr;
                            spi_mosi  <= byte_addr[4'd15];
                        end else if (bit_cnt == 6'd23) begin
                            shift_out <= {6'd0, wdata};
                            spi_mosi  <= 1'b0;
                        end else begin
                            shift_out <= {shift_out[14:0], 1'b0};
                            spi_mosi  <= shift_out[4'd14];
                        end
                    end
                end
            end
        end
    end

endmodule
