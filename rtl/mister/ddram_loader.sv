// SPDX-License-Identifier: GPL-2.0-or-later
//
// F3 loads CS0 (16 MiB) and F4 loads CS1 (8 MiB): the N-Gage QD's two
// flash chips. A file of another length is refused (size_error) and its
// chip counts as not loaded, which keeps the CPU in reset. (Until
// 2026-12-07 an 8 MiB and a 16 MiB file chose the original N-Gage's
// layout of three chips; the core is a QD's alone now.)
module ddram_loader #(
	parameter logic [28:0] CS0_BASE = 29'h0620_0000,   // 0x31000000 / 8
	parameter logic [28:0] CS1_BASE = 29'h0640_0000    // 0x32000000 / 8
) (
	input  logic        clk,
	input  logic        reset,

	input  logic        ioctl_download,
	input  logic [15:0] ioctl_index,
	input  logic        ioctl_wr,
	input  logic [26:0] ioctl_addr,
	input  logic [15:0] ioctl_dout,
	output logic        ioctl_wait,
	input  logic        preserve_c,
	output logic        size_error = 1'b0,

	input  logic        ddram_busy,
	output logic  [7:0] ddram_burstcnt,
	output logic [28:0] ddram_addr,
	output logic [63:0] ddram_din,
	output logic  [7:0] ddram_be,
	output logic        ddram_we,
	output logic        ddram_rd,

	output logic  [1:0] loaded
);
	localparam logic [26:0] CHIP_BYTES = 27'h080_0000;
	wire is_cs0 = ioctl_index[5:0] == 6'd3;
	wire is_cs1 = ioctl_index[5:0] == 6'd4;
	wire in_range = ioctl_addr < (is_cs0 ? CHIP_BYTES << 1 : CHIP_BYTES);
	wire protected_word = is_cs1 && preserve_c &&
	                      ioctl_addr >= (CHIP_BYTES >> 1) && ioctl_addr < CHIP_BYTES;

	logic dl_q, too_large;
	logic [1:0] chip;
	logic [26:0] last_addr;

	// the file that ended was the whole chip: CS0 two chip sizes, CS1 one
	wire whole = last_addr == (chip[0] ? CHIP_BYTES << 1 : CHIP_BYTES) - 27'd2;

	assign ddram_burstcnt = 8'd1;
	assign ddram_rd = 1'b0;
	assign ioctl_wait = ddram_we;

	always_ff @(posedge clk) begin
		dl_q <= ioctl_download;
		size_error <= 1'b0;
		if (ddram_we && !ddram_busy) ddram_we <= 1'b0;

		if (ioctl_download && !dl_q) begin
			chip <= {is_cs1, is_cs0};
			loaded <= loaded & ~{is_cs1, is_cs0};
			last_addr <= '1;
			too_large <= 1'b0;
		end
		if (ioctl_download && ioctl_wr) begin
			last_addr <= ioctl_addr;
			if (!in_range) too_large <= 1'b1;
			if (in_range && !protected_word) begin
				ddram_we   <= 1'b1;
				ddram_addr <= (is_cs0 ? CS0_BASE : CS1_BASE) + {5'd0, ioctl_addr[26:3]};
				ddram_din  <= {4{ioctl_dout}};
				ddram_be   <= 8'b11 << {ioctl_addr[2:1], 1'b0};
			end
		end
		if (!ioctl_download && dl_q) begin
			if (!too_large && whole) loaded <= loaded | chip;
			else size_error <= 1'b1;
		end

		if (reset) begin
			ddram_we <= 1'b0;
			loaded <= 2'b00;
			dl_q <= 1'b0;
		end
	end
endmodule
