// ==================================================================
// SYNTHESIZABLE SPI SERIAL SRAM SLAVE (1:1 비트 매핑 완벽 호환)
// ==================================================================
module spi_sram_slave #(
    parameter ADDR_BITS = 6
)(
    input  wire clk,
    input  wire rst_n,
    input  wire spi_cs_n,
    input  wire spi_sck,
    input  wire spi_mosi,
    output reg  spi_miso
);

    localparam CMD_WRSR  = 8'h01;
    localparam CMD_WRITE = 8'h02;
    localparam CMD_READ  = 8'h03;

    reg [7:0] mem [0:(1<<ADDR_BITS)-1];

    reg cs_d;
    reg sck_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cs_d  <= 1'b1;
            sck_d <= 1'b0;
        end else begin
            cs_d  <= spi_cs_n;
            sck_d <= spi_sck;
        end
    end

    wire cs_falling  = (cs_d == 1'b1) && (spi_cs_n == 1'b0);
    wire sck_rising  = (sck_d == 1'b0) && (spi_sck == 1'b1);
    wire sck_falling = (sck_d == 1'b1) && (spi_sck == 1'b0);

    localparam ST_IDLE = 2'd0;
    localparam ST_CMD  = 2'd1;
    localparam ST_ADDR = 2'd2;
    localparam ST_DATA = 2'd3;

    reg [1:0]  state;
    reg [3:0]  bit_cnt;
    reg [7:0]  cmd_reg;
    reg [15:0] addr_reg;
    reg [7:0]  shift_in;
    reg [7:0]  shift_out;

    wire [7:0]           next_byte = {shift_in[6:0], spi_mosi};
    wire [ADDR_BITS-1:0] next_addr = addr_reg[ADDR_BITS-1:0] + {{(ADDR_BITS-1){1'b0}}, 1'b1};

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
            if (spi_cs_n) begin
                state    <= ST_IDLE;
                bit_cnt  <= 4'd0;
                spi_miso <= 1'b0;
            end else if (cs_falling) begin
                state    <= ST_CMD;
                bit_cnt  <= 4'd0;
                shift_in <= 8'd0;
            end else begin
                if (sck_rising) begin
                    shift_in <= next_byte;
                    case (state)
                        ST_CMD: begin
                            if (bit_cnt == 4'd7) begin
                                cmd_reg <= next_byte;
                                bit_cnt <= 4'd0;
                                if (next_byte == CMD_WRSR)
                                    state <= ST_IDLE;
                                else
                                    state <= ST_ADDR;
                            end else begin
                                bit_cnt <= bit_cnt + 4'd1;
                            end
                        end
                        ST_ADDR: begin
                            addr_reg <= {addr_reg[14:0], spi_mosi};
                            if (bit_cnt == 4'd15) begin
                                bit_cnt <= 4'd0;
                                state   <= ST_DATA;
                                if (cmd_reg == CMD_READ) begin
                                    // 첫 번째 데이터 바이트의 MSB를 SCK 상승 직후 즉시 준비
                                    spi_miso  <= mem[{addr_reg[ADDR_BITS-2:0], spi_mosi}][7];
                                    shift_out <= {mem[{addr_reg[ADDR_BITS-2:0], spi_mosi}][6:0], 1'b0};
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
                                addr_reg <= addr_reg + 16'd1;
                                if (cmd_reg == CMD_READ) begin
                                    // 두 번째 데이터 바이트의 MSB를 SCK 상승 직후 즉시 준비
                                    spi_miso  <= mem[next_addr][7];
                                    shift_out <= {mem[next_addr][6:0], 1'b0};
                                end
                            end else begin
                                bit_cnt <= bit_cnt + 4'd1;
                            end
                        end
                        default: state <= ST_IDLE;
                    endcase
                end

                // SCK 하강 에지: 나머지 7비트 순차 출력 (bit_cnt 1..7)
                if (sck_falling && state == ST_DATA && cmd_reg == CMD_READ && (bit_cnt != 4'd0)) begin
                    spi_miso  <= shift_out[7];
                    shift_out <= {shift_out[6:0], 1'b0};
                end
            end
        end
    end
endmodule
