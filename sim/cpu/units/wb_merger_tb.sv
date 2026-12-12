// SPDX-License-Identifier: GPL-3.0-or-later
// Drive the cache NXT ports. A response belongs to the beat already
// visible on the bus, even when the next beat changes owners.
module wb_merger_tb;
    logic clk, reset, c, d, ack, err, last_c, last_d;
    logic [31:0] ca, da;
    wire code_ack, data_ack, code_err, data_err, safe, owner;
    wire cyc, stb, we;
    wire [3:0] sel;
    wire [31:0] adr, dat;
    wire [2:0] cti;
    wire [1:0] bte;

    arm925t_wb_merger dut (
        .i_clk(clk), .i_reset(reset),
        .i_c_wb_stb(c), .i_c_wb_cyc(c), .i_c_wb_wen(1'b0),
        .i_c_wb_sel(4'hf), .i_c_wb_dat(~ca), .i_c_wb_adr(ca),
        .i_c_wb_cti(last_c ? 3'b111 : 3'b010), .i_c_wb_bte(2'b01),
        .o_c_wb_ack(code_ack), .o_c_wb_err(code_err),
        .o_c_wb_no_late_error(safe), .o_dbg_data_owner(owner),
        .i_d_wb_stb(d), .i_d_wb_cyc(d), .i_d_wb_wen(1'b1),
        .i_d_wb_sel(4'h3), .i_d_wb_dat(~da), .i_d_wb_adr(da),
        .i_d_wb_cti(last_d ? 3'b111 : 3'b010), .i_d_wb_bte(2'b00),
        .o_d_wb_ack(data_ack), .o_d_wb_err(data_err),
        .o_wb_cyc(cyc), .o_wb_stb(stb), .o_wb_wen(we), .o_wb_sel(sel),
        .o_wb_dat(dat), .o_wb_adr(adr), .o_wb_cti(cti), .o_wb_bte(bte),
        .i_wb_ack(ack), .i_wb_err(err), .i_wb_no_late_error(ack)
    );

    task automatic tick(input logic expect_data, input logic active);
        #1;
        if (!reset) begin
            assert (!(ack || err) || (cyc && stb));
            assert (code_ack == (!owner && (ack || err)));
            assert (data_ack == (owner && (ack || err)));
            assert (code_err == (!owner && err) && data_err == (owner && err));
            assert (safe == (!owner && ack));
        end
        clk = 1; #1; clk = 0;
        assert (owner == expect_data && cyc == active && stb == active);
        if (active) begin
            assert (we == expect_data && sel == (expect_data ? 4'h3 : 4'hf));
            assert (adr == (expect_data ? da : ca) && dat == ~adr);
            assert (cti == ((expect_data ? last_d : last_c) ? 3'b111 : 3'b010));
            assert (bte == (expect_data ? 2'b00 : 2'b01));
        end
        ack = 0; err = 0;
    endtask

    initial begin
        clk = 0; reset = 1; ack = 0; err = 0;
        c = 0; d = 0; ca = 8; da = 64; last_c = 0; last_d = 0;
        tick(0,0); reset = 0;
        c = 1; tick(0,1);
        d = 1; tick(0,1); // data waits while code is stalled
        ack = 1; ca = 12; tick(0,1);
        ack = 1; ca = 0; tick(0,1);
        ack = 1; ca = 4; last_c = 1; tick(0,1);
        ack = 1; ca = 16; tick(1,0); // EOB with both clients ready
        tick(1,1);
        tick(1,1);
        ack = 1; da = 68; last_d = 1; tick(1,1);
        err = 1; d = 0; tick(0,0);
        tick(0,1);
        err = 1; c = 0; tick(0,0);
        d = 1; da = 72; tick(1,0); // request from idle
        tick(1,1);
        ack = 1; da = 76; tick(1,1); // same owner, consecutive EOBs
        ack = 1; d = 0; tick(1,0);
        c = 1; tick(0,0);
        reset = 1; c = 0; tick(0,0);
        reset = 0; tick(0,0);
        $display("PASS Wishbone stalls, wrap, owner changes, errors and reset");
        $finish;
    end
endmodule
