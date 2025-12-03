// SPDX-FileCopyrightText: 2020 Efabless Corporation
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
// SPDX-License-Identifier: Apache-2.0

`default_nettype none
/*
 *-------------------------------------------------------------
 *
 * user_proj_example
 *
 * This module instantiates the Microwatt SoC with proper UART
 * connections. The SoC is connected to the Caravel Wishbone slave
 * interface. UART TX/RX are mapped to separate IO pads:
 * - UART TX: io_out[0] (GPIO_0 configured as output)
 * - UART RX: io_in[1] (GPIO_1 configured as input)
 * 
 * Logic Analyzer and IRQ are unused/tied off.
 * The parameter BITS is set to 2 for the two UART pins.
 *
 * POWER PINS: Uses VPWR/VGND naming convention for macro integration.
 * The wrapper will connect Caravel's vccd1/vssd1 to these pins.
 *
 * FIX: Added (* keep *) attributes to prevent synthesis from
 * optimizing constant-driven outputs, which causes LVS mismatches.
 *
 *-------------------------------------------------------------
 */

module user_proj_example #(
    parameter BITS = 2  // Two pins: TX (GPIO_0) and RX (GPIO_1)
)(
`ifdef USE_POWER_PINS
    inout vccd1,	// User area 1 1.8V supply
    inout vssd1,	// User area 1 digital ground
`endif

    // Wishbone Slave ports (WB MI A)
    input wb_clk_i,
    input wb_rst_i,
    input wbs_stb_i,
    input wbs_cyc_i,
    input wbs_we_i,
    input [3:0] wbs_sel_i,
    input [31:0] wbs_dat_i,
    input [31:0] wbs_adr_i,
    output wbs_ack_o,
    output [31:0] wbs_dat_o,

    // Logic Analyzer Signals
    input  [127:0] la_data_in,
    output [127:0] la_data_out,
    input  [127:0] la_oenb,

    // IOs
    input  [BITS-1:0] io_in,
    output [BITS-1:0] io_out,
    output [BITS-1:0] io_oeb,

    // IRQ
    output [2:0] irq
);

    // Wire for unused SoC error signal (Caravel WB has no err)
    (* keep = "true" *) wire unused_err;

    // =========================================================================
    // FIX FOR LVS: Prevent synthesis from optimizing constant-driven outputs
    // 
    // PROBLEM: When outputs are tied to constants (like la_data_out = 128'b0),
    // synthesis optimizes them, causing net renaming and LVS mismatches.
    //
    // SOLUTION: Use (* keep *) attributes on intermediate wires to preserve
    // the signal hierarchy and prevent constant propagation.
    // =========================================================================

    // -------------------------------------------------------------------------
    // IO Output Enable - preserved wires
    // -------------------------------------------------------------------------
    (* keep = "true" *) wire io_oeb_tx;  // GPIO_0 output enable (TX)
    (* keep = "true" *) wire io_oeb_rx;  // GPIO_1 output enable (RX)
    
    assign io_oeb_tx = 1'b0;  // Active low: 0 = output enabled (for TX)
    assign io_oeb_rx = 1'b1;  // Active low: 1 = output disabled/high-z (for RX)
    
    assign io_oeb[0] = io_oeb_tx;
    assign io_oeb[1] = io_oeb_rx;

    // -------------------------------------------------------------------------
    // IO Output Data - preserved wires
    // -------------------------------------------------------------------------
    (* keep = "true" *) wire io_out_rx_pad;
    
    assign io_out_rx_pad = 1'b0;  // RX pad doesn't drive output
    assign io_out[1] = io_out_rx_pad;

    // -------------------------------------------------------------------------
    // Logic Analyzer Output - preserved with generate block
    // Each bit gets its own kept wire to prevent any reordering/collapsing
    // -------------------------------------------------------------------------
    (* keep = "true" *) wire [127:0] la_data_out_kept;
    
    genvar i;
    generate
        for (i = 0; i < 128; i = i + 1) begin : la_keep_gen
            (* keep = "true" *) wire la_bit_tied;
            assign la_bit_tied = 1'b0;
            assign la_data_out_kept[i] = la_bit_tied;
        end
    endgenerate
    
    assign la_data_out = la_data_out_kept;

    // -------------------------------------------------------------------------
    // IRQ - preserved wires  
    // -------------------------------------------------------------------------
    (* keep = "true" *) wire [2:0] irq_kept;
    
    (* keep = "true" *) wire irq_bit0, irq_bit1, irq_bit2;
    assign irq_bit0 = 1'b0;
    assign irq_bit1 = 1'b0;
    assign irq_bit2 = 1'b0;
    assign irq_kept = {irq_bit2, irq_bit1, irq_bit0};
    
    assign irq = irq_kept;

    // =========================================================================
    // Microwatt SoC Instantiation
    // =========================================================================
    
    microwatt_soc microwatt_soc_inst (
    `ifdef USE_POWER_PINS
        .vccd1(vccd1),
        .vssd1(vssd1),
    `endif
        .sys_clk(wb_clk_i),
        .sys_rst(wb_rst_i),
        
        // UART connections - separate pins for TX and RX
        .serial_tx(io_out[0]),        // TX on GPIO_0 (output)
        .serial_rx(io_in[1]),         // RX on GPIO_1 (input)
        
        // Wishbone slave interface
        .mgmt_wb_cyc(wbs_cyc_i),
        .mgmt_wb_stb(wbs_stb_i),
        .mgmt_wb_we(wbs_we_i),
        .mgmt_wb_adr(wbs_adr_i[29:0]),  // 30-bit address
        .mgmt_wb_dat_w(wbs_dat_i),
        .mgmt_wb_dat_r(wbs_dat_o),
        .mgmt_wb_sel(wbs_sel_i),
        .mgmt_wb_ack(wbs_ack_o),
        .mgmt_wb_err(unused_err)        // Error signal (unused)
    );

endmodule

`default_nettype wire