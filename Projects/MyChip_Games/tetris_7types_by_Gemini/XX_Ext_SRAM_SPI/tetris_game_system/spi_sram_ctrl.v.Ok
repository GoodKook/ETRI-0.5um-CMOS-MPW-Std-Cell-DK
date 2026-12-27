// ====================================================================
// 1. SPI SERIAL RAM CONTROLLER (행 단위 10-bit 읽기/쓰기 브릿지)
// - Microchip 23K256 / 23LC512 호환 (0x03 Read, 0x02 Write, 16-bit Addr)
// - CS_N 셋업 시간(t_CSS) 1클럭 및 최소 High 홀드 시간(t_CPH) 보장
// ====================================================================
module spi_sram_ctrl (
    input  wire        clk,
    input  wire        rst_n,

    // 내부 버스 인터페이스
    input  wire        req,
    input  wire        we,
    input  wire [4:0]  row_addr,
    input  wire [9:0]  wdata,
    output reg  [9:0]  rdata,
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
    reg [39:0] shift_out;
    reg [15:0] shift_in;
    reg        is_write;
    reg [1:0]  cs_high_cnt;
    reg        cs_setup;

    wire [15:0] byte_addr = {10'd0, row_addr, 1'b0};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            spi_cs_n    <= 1'b1;
            spi_sck     <= 1'b0;
            spi_mosi    <= 1'b0;
            busy        <= 1'b0;
            done        <= 1'b0;
            bit_cnt     <= 6'd0;
            shift_out   <= 40'd0;
            shift_in    <= 16'd0;
            rdata       <= 10'd0;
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
                    shift_out   <= { (we ? CMD_WRITE : CMD_READ), byte_addr, {6'd0, wdata} };
                    spi_mosi    <= (we ? CMD_WRITE[3'd7] : CMD_READ[3'd7]);
                end
            end else if (cs_setup) begin
                cs_setup <= 1'b0;
                spi_sck  <= 1'b0;
            end else begin
                if (spi_sck == 1'b0) begin
                    spi_sck <= 1'b1;
                    if (bit_cnt >= 6'd24) begin
                        shift_in <= {shift_in[14:0], spi_miso};
                    end
                end else begin
                    spi_sck <= 1'b0;
                    if (bit_cnt == 6'd39) begin
                        busy        <= 1'b0;
                        done        <= 1'b1;
                        spi_cs_n    <= 1'b1;
                        cs_high_cnt <= 2'd0;
                        if (!is_write) begin
                            rdata <= shift_in[9:0];
                        end
                    end else begin
                        bit_cnt   <= bit_cnt + 6'd1;
                        shift_out <= {shift_out[38:0], 1'b0};
                        spi_mosi  <= shift_out[6'd38];
                    end
                end
            end
        end
    end

endmodule
