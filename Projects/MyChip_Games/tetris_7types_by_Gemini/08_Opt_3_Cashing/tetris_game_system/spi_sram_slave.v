// ====================================================================
// 5. SYNTHESIZABLE SPI SERIAL SRAM SLAVE (Microchip 23K256/23LC512 호환)
// ====================================================================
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

    localparam CMD_WRITE = 8'h02;
    localparam CMD_READ  = 8'h03;

    reg [7:0] mem [0:(1<<ADDR_BITS)-1];

    reg [1:0] cs_sync;
    reg [1:0] sck_sync;
    reg [1:0] mosi_sync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cs_sync   <= 2'b11;
            sck_sync  <= 2'b00;
            mosi_sync <= 2'b00;
        end else begin
            cs_sync   <= {cs_sync[1'd0],   spi_cs_n};
            sck_sync  <= {sck_sync[1'd0],  spi_sck};
            mosi_sync <= {mosi_sync[1'd0], spi_mosi};
        end
    end

    wire cs_active   = ~cs_sync[1'd1];
    wire cs_falling  = (cs_sync == 2'b10);
    wire sck_rising  = (sck_sync == 2'b01);
    wire sck_falling = (sck_sync == 2'b10);
    wire mosi_bit    = mosi_sync[1'd1];

    localparam ST_IDLE  = 2'd0;
    localparam ST_CMD   = 2'd1;
    localparam ST_ADDR  = 2'd2;
    localparam ST_DATA  = 2'd3;

    reg [1:0]  state;
    reg [3:0]  bit_cnt;
    reg [7:0]  cmd_reg;
    reg [15:0] addr_reg;
    reg [7:0]  shift_in;
    reg [7:0]  shift_out;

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
            if (!cs_active) begin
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

                if (sck_falling && state == ST_DATA && cmd_reg == CMD_READ) begin
                    spi_miso  <= shift_out[3'd7];
                    shift_out <= {shift_out[6:0], 1'b0};
                end
            end
        end
    end

endmodule
