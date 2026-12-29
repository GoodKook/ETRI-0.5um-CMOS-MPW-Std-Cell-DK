// ==================================================================
// SYNTHESIZABLE SPI SERIAL SRAM SLAVE (Microchip 23K256/23LC512 호환)
// - FPGA 검증용 단일 시스템 클럭(clk) 동기식 오버샘플링 설계
// - 지원 명령어: 0x03 (READ), 0x02 (WRITE), 16-bit 주소, 순차 주소 증가
// ==================================================================
module spi_sram_slave #(
    parameter ADDR_BITS = 6  // 2^6 = 64 Bytes (테트리스 보드 40 Bytes 수용)
)(
    input  wire clk,         // FPGA 시스템 클럭 (마스터와 동일 클럭 사용)
    input  wire rst_n,       // Active-Low 리셋

    // SPI 슬레이브 인터페이스 (4핀)
    input  wire spi_cs_n,
    input  wire spi_sck,
    input  wire spi_mosi,
    output reg  spi_miso
);

    localparam CMD_WRITE = 8'h02;
    localparam CMD_READ  = 8'h03;

    // 내부 메모리 배열 (64 x 8-bit = 512 bits)
    reg [7:0] mem [0:(1<<ADDR_BITS)-1];

    // SPI 입력 신호 동기화 및 에지 검출 레지스터
    reg [1:0] cs_sync;
    reg [1:0] sck_sync;
    reg [1:0] mosi_sync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cs_sync   <= 2'b11;
            sck_sync  <= 2'b00;
            mosi_sync <= 2'b00;
        end else begin
            cs_sync   <= {cs_sync[0],   spi_cs_n};
            sck_sync  <= {sck_sync[0],  spi_sck};
            mosi_sync <= {mosi_sync[0], spi_mosi};
        end
    end

    wire cs_active   = ~cs_sync[1];
    wire cs_falling  = (cs_sync == 2'b10);
    wire sck_rising  = (sck_sync == 2'b01);
    wire sck_falling = (sck_sync == 2'b10);
    wire mosi_bit    = mosi_sync[1];

    // 슬레이브 상태 머신
    localparam ST_IDLE  = 2'd0;
    localparam ST_CMD   = 2'd1; // 8-bit 명령어 수신
    localparam ST_ADDR  = 2'd2; // 16-bit 주소 수신
    localparam ST_DATA  = 2'd3; // 8-bit 단위 연속 데이터 Read/Write

    reg [1:0]  state;
    reg [3:0]  bit_cnt;
    reg [7:0]  cmd_reg;
    reg [15:0] addr_reg;
    reg [7:0]  shift_in;
    reg [7:0]  shift_out;

    // 다음 비트 수신 시 완성될 8-bit 데이터
    wire [7:0] next_byte = {shift_in[6:0], mosi_bit};

    integer k;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= ST_IDLE;
            bit_cnt   <= 4'd0;
            cmd_reg   <= 8'd0;
            addr_reg  <= 16'd0;
            shift_in  <= 8'd0;
            shift_out <= 8'd0;
            spi_miso  <= 1'b0;
            for (k = 0; k < (1<<ADDR_BITS); k = k + 1) begin
                mem[k] <= 8'd0;
            end
        end else begin
            // CS_N이 High로 올라가면 즉시 상태 초기화
            if (!cs_active) begin
                state    <= ST_IDLE;
                bit_cnt  <= 4'd0;
                spi_miso <= 1'b0;
            end else if (cs_falling) begin
                state    <= ST_CMD;
                bit_cnt  <= 4'd0;
                shift_in <= 8'd0;
            end else begin
                // 1. SPI Mode 0: SCK 상승 에지에서 MOSI 샘플링
                if (sck_rising) begin
                    shift_in <= next_byte;

                    case (state)
                        ST_CMD: begin
                            if (bit_cnt == 4'd7) begin
                                cmd_reg <= next_byte;
                                bit_cnt <= 4'd0;
                                state   <= ST_ADDR;
                            end else begin
                                bit_cnt <= bit_cnt + 4'd1;
                            end
                        end

                        ST_ADDR: begin
                            addr_reg <= {addr_reg[14:0], mosi_bit};
                            if (bit_cnt == 4'd15) begin
                                bit_cnt <= 4'd0;
                                state   <= ST_DATA;
                                // READ 명령인 경우 16번째 주소 비트 수신 직후 첫 바이트 프리로드
                                if (cmd_reg == CMD_READ) begin
                                    shift_out <= mem[{addr_reg[ADDR_BITS-2:0], mosi_bit}];
                                end
                            end else begin
                                bit_cnt <= bit_cnt + 4'd1;
                            end
                        end

                        ST_DATA: begin
                            if (bit_cnt == 4'd7) begin
                                bit_cnt <= 4'd0;
                                if (cmd_reg == CMD_WRITE) begin
                                    mem[addr_reg[ADDR_BITS-1:0]] <= next_byte;
                                end
                                // 다음 바이트 연속 접근을 위해 주소 증가 및 다음 데이터 로드
                                addr_reg <= addr_reg + 16'd1;
                                if (cmd_reg == CMD_READ) begin
                                    shift_out <= mem[addr_reg[ADDR_BITS-1:0] + {{(ADDR_BITS-1){1'b0}}, 1'b1}];
                                end
                            end else begin
                                bit_cnt <= bit_cnt + 4'd1;
                            end
                        end

                        default: state <= ST_IDLE;
                    endcase
                end

                // 2. SPI Mode 0: SCK 하강 에지에서 MISO 출력 갱신
                if (sck_falling && state == ST_DATA && cmd_reg == CMD_READ) begin
                    spi_miso  <= shift_out[7];
                    shift_out <= {shift_out[6:0], 1'b0};
                end
            end
        end
    end

endmodule
