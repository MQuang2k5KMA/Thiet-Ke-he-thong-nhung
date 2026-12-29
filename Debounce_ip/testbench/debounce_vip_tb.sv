
`timescale 1ns / 1ps

import axi_vip_pkg::*;
import debounce_test_axi_vip_0_0_pkg::*;

module debounce_vip_tb;

    //==================================================
    // 1. CLOCK, RESET, BUTTON
    //==================================================

    bit aclk = 0;
    bit aresetn = 0;

    bit [3:0] btn_raw = 4'b0000;
    wire irq;

    always #5 aclk = ~aclk;

    //==================================================
    // 2. REGISTER ADDRESS
    //==================================================

    // Luu y: thay dia chi BASE theo Address Editor
    localparam xil_axi_ulong BASE_ADDR = 32'hC0000000;

    localparam xil_axi_ulong ADDR_CONTROL = BASE_ADDR + 32'h00;
    localparam xil_axi_ulong ADDR_STATE   = BASE_ADDR + 32'h04;
    localparam xil_axi_ulong ADDR_PRESS   = BASE_ADDR + 32'h08;
    localparam xil_axi_ulong ADDR_RELEASE = BASE_ADDR + 32'h0C;

    xil_axi_prot_t prot = 0;
    xil_axi_resp_t resp;

    bit [31:0] data_rd;

    //==================================================
    // 3. DESIGN UNDER TEST
    //==================================================

    debounce_test_wrapper DUT (
        .aclk_0     (aclk),
        .aresetn_0  (aresetn),
        .btn_raw_0  (btn_raw),
        .irq_0      (irq)
    );

    //==================================================
    // 4. AXI VIP MASTER
    //==================================================

    debounce_test_axi_vip_0_0_mst_t master_agent;

    //==================================================
    // 5. AXI WRITE TASK
    //==================================================

    task automatic axi_write(
        input xil_axi_ulong addr,
        input bit [31:0] data
    );
    begin
        master_agent.AXI4LITE_WRITE_BURST(
            addr, prot, data, resp
        );

        if (resp == XIL_AXI_RESP_OKAY)
            $display("[PASS] WRITE addr=%h data=%h", addr, data);
        else
            $display("[FAIL] WRITE addr=%h resp=%h", addr, resp);
    end
    endtask

    //==================================================
    // 6. AXI READ TASK
    //==================================================

    task automatic axi_read(
        input xil_axi_ulong addr,
        output bit [31:0] data
    );
    begin
        master_agent.AXI4LITE_READ_BURST(
            addr, prot, data, resp
        );

        if (resp == XIL_AXI_RESP_OKAY)
            $display("[READ] addr=%h data=%h", addr, data);
        else
            $display("[FAIL] READ addr=%h resp=%h", addr, resp);
    end
    endtask

    //==================================================
    // 7. TEST PROGRAM
    //==================================================

    initial begin

        // Create AXI VIP master agent
        master_agent = new(
            "Master VIP",
            DUT.debounce_test_i.axi_vip_0.inst.IF
        );

        master_agent.set_agent_tag("Master VIP");
        master_agent.set_verbosity(400);
        master_agent.start_master();

        // Reset
        $display("==================================");
        $display("       DEBOUNCE IP TEST");
        $display("==================================");

        #50;
        aresetn = 1'b1;
        #50;

        //==================================================
        // TEST 1: CONTROL REGISTER
        //==================================================

        $display("\n========== TEST 1: CONTROL ==========");

        // Enable = 1, IRQ Enable = 1
        axi_write(ADDR_CONTROL, 32'h00000003);

        #20;
        axi_read(ADDR_CONTROL, data_rd);

        if (data_rd[1:0] == 2'b11)
            $display("[PASS] CONTROL REGISTER");
        else
            $display("[FAIL] CONTROL REGISTER");

        //==================================================
        // TEST 2: INITIAL STATE
        //==================================================

        $display("\n========== TEST 2: STATE ==========");

        axi_read(ADDR_STATE, data_rd);

        if (data_rd[3:0] == 4'b0000)
            $display("[PASS] INITIAL STATE = 0000");
        else
            $display("[FAIL] INITIAL STATE");

        //==================================================
        // TEST 3: BUTTON PRESS
        //==================================================

        $display("\n========== TEST 3: PRESS ==========");

        // Press BTN0
        btn_raw = 4'b0001;

        // Wait for debounce: 20 ms
        #21ms;

        // Check current button state
        axi_read(ADDR_STATE, data_rd);

        if (data_rd[3:0] == 4'b0001)
            $display("[PASS] BTN0 STATE");
        else
            $display("[FAIL] BTN0 STATE");

        // Check PRESS pending
        axi_read(ADDR_PRESS, data_rd);

        if (data_rd[0] == 1'b1)
            $display("[PASS] PRESS FLAG");
        else
            $display("[FAIL] PRESS FLAG");

        // Clear PRESS flag (write 1)
        axi_write(ADDR_PRESS, 32'h00000001);

        #20;
        axi_read(ADDR_PRESS, data_rd);

        if (data_rd[0] == 1'b0)
            $display("[PASS] PRESS CLEAR");
        else
            $display("[FAIL] PRESS CLEAR");

        //==================================================
        // TEST 4: BUTTON RELEASE
        //==================================================

        $display("\n========== TEST 4: RELEASE ==========");

        // Release BTN0
        btn_raw = 4'b0000;

        // Wait for debounce: 20 ms
        #21ms;

        // Check STATE
        axi_read(ADDR_STATE, data_rd);

        if (data_rd[3:0] == 4'b0000)
            $display("[PASS] RELEASE STATE");
        else
            $display("[FAIL] RELEASE STATE");

        // Check RELEASE pending
        axi_read(ADDR_RELEASE, data_rd);

        if (data_rd[0] == 1'b1)
            $display("[PASS] RELEASE FLAG");
        else
            $display("[FAIL] RELEASE FLAG");

        // Clear RELEASE flag
        axi_write(ADDR_RELEASE, 32'h00000001);

        #20;
        axi_read(ADDR_RELEASE, data_rd);

        if (data_rd[0] == 1'b0)
            $display("[PASS] RELEASE CLEAR");
        else
            $display("[FAIL] RELEASE CLEAR");

        //==================================================
        // TEST 5: INTERRUPT
        //==================================================

        $display("\n========== TEST 5: IRQ ==========");

        // Ensure pending flags are clear
        axi_write(ADDR_PRESS,   32'h0000000F);
        axi_write(ADDR_RELEASE, 32'h0000000F);

        #20;

        // Press BTN1
        btn_raw = 4'b0010;

        // Wait for debounce
        #21ms;

        // Check IRQ
        if (irq == 1'b1)
            $display("[PASS] IRQ ENABLED");
        else
            $display("[FAIL] IRQ ENABLED");

        // Disable IRQ, keep debounce enabled
        axi_write(ADDR_CONTROL, 32'h00000001);

        #20;

        if (irq == 1'b0)
            $display("[PASS] IRQ DISABLED");
        else
            $display("[FAIL] IRQ DISABLED");

        //==================================================
        // END SIMULATION
        //==================================================

        $display("\n==================================");
        $display("      TESTBENCH FINISHED");
        $display("==================================");

        #100;
        $finish;

    end

endmodule
