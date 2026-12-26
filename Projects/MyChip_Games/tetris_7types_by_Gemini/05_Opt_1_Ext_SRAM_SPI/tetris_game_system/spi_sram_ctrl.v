//===================================================================
// 0. SPI SERIAL RAM CONTROLLER (행 단위 10-bit 데이터 읽기/쓰기 브릿지)
//===================================================================
module spi_sram_ctrl (
    input wire clk,
    input wire rst_n,
    // 내부 버스 인터페이스
    input wire req, // 트랜잭션 요청 (1클럭 펄스 또는 유지)
    input wire we, // 1: Write, 0: Read
    input wire [4:0] row_addr, // 보드 Y 좌표 (0 ~ 19)
    input wire [9:0] wdata, // 쓸 10-bit 행 데이터
    output reg [9:0] rdata, // 읽은 10-bit 행 데이터
    output reg busy, // 통신 진행 중 플래그
    output reg done, // 완료 펄스 (1클럭)
    // 외부 SPI 시리얼 RAM 핀 (4핀)
    output reg spi_cs_n,
    output reg spi_sck,
    output reg spi_mosi,
    input wire spi_miso ); // SPI SRAM 표준 명령어 (23K256 등 16-bit 주소 모드 기준)

    localparam CMD_READ = 8'h03;
    localparam CMD_WRITE = 8'h02;

    reg [5:0] bit_cnt; // 총 40비트 (8b CMD + 16b ADDR + 16b DATA)
    reg [39:0] shift_out;
    reg [15:0] shift_in;
    reg is_write; // 행 주소를 바이트 주소로 변환 (행당 2바이트: row_addr * 2)
    wire [15:0] byte_addr = {10'd0, row_addr, 1'b0};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            spi_cs_n <= 1'b1;
            spi_sck <= 1'b0; spi_mosi <= 1'b0;
            busy <= 1'b0;
            done <= 1'b0;
            bit_cnt <= 6'd0;
            shift_out <= 40'd0;
            shift_in <= 16'd0;
            rdata <= 10'd0;
            is_write <= 1'b0;
        end else begin
            done <= 1'b0;
            if (!busy) begin
                spi_cs_n <= 1'b1;
                spi_sck <= 1'b0;
                if (req) begin
                    busy <= 1'b1;
                    is_write <= we;
                    bit_cnt <= 6'd0;
                    spi_cs_n <= 1'b0; // 전송 프레임 구성: [CMD(8)] + [ADDR(16)] + [DATA(16)]
                    shift_out <= { (we ? CMD_WRITE : CMD_READ), byte_addr, {6'd0, wdata} };
                    spi_mosi <= (we ? CMD_WRITE[7] : CMD_READ[7]); 
                end
            end else begin // 시스템 클럭의 1/2 속도로 SPI_SCK 생성 (SPI Mode 0: 상승에지 샘플, 하강에지 시프트)
                if (spi_sck == 1'b0) begin
                    spi_sck <= 1'b1; // 데이터 구간(비트 24~39)에서 MISO 샘플링
                    if (bit_cnt >= 6'd24) begin
                        shift_in <= {shift_in[14:0], spi_miso};
                    end
                end else begin
                    spi_sck <= 1'b0;
                    if (bit_cnt == 6'd39) begin // 40비트 전송 완료
                        busy <= 1'b0;
                        done <= 1'b1;
                        spi_cs_n <= 1'b1;
                        if (!is_write) begin
                            rdata <= shift_in[9:0];
                        end
                    end else begin
                        bit_cnt <= bit_cnt + 6'd1;
                        shift_out <= {shift_out[38:0], 1'b0};
                        spi_mosi <= shift_out[38];
                    end
                end
            end
        end
    end

endmodule
