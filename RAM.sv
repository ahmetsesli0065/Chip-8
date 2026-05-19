module memory_unit (
    input  logic        clk,
    input  logic [14:0] mem_addr_a,
    input  logic [14:0] mem_addr_b,
    output logic [7:0]  mem_data_a,
    output logic [7:0]  mem_data_b,
    input  logic [14:0] write_addr,
    input  logic [7:0]  write_data,
    input  logic        write_en
);

    logic [7:0] ram [0:32767];

    initial begin
        $readmemh("font.hex", ram, 15'h0000);
        $readmemh("game0.hex", ram, 15'h0200);
        
        $readmemh("font.hex", ram, 15'h1000);
        $readmemh("game1.hex", ram, 15'h1200);
        
        $readmemh("font.hex", ram, 15'h2000);
        $readmemh("game2.hex", ram, 15'h2200);
        
        $readmemh("font.hex", ram, 15'h3000);
        $readmemh("game3.hex", ram, 15'h3200);
        
        $readmemh("font.hex", ram, 15'h4000);
        $readmemh("game4.hex", ram, 15'h4200);
        
        $readmemh("font.hex", ram, 15'h5000);
        $readmemh("game5.hex", ram, 15'h5200);
        
        $readmemh("font.hex", ram, 15'h6000);
        $readmemh("game6.hex", ram, 15'h6200);
        
        $readmemh("font.hex", ram, 15'h7000);
        $readmemh("game7.hex", ram, 15'h7200);
    end

    always_ff @(posedge clk) begin
        if (write_en)
            ram[write_addr] <= write_data;
        mem_data_a <= ram[mem_addr_a];
        mem_data_b <= ram[mem_addr_b];
    end

endmodule