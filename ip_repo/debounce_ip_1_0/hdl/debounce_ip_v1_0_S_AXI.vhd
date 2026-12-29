
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity debounce_ip_v1_0_S_AXI is
    generic (
        C_DEBOUNCE_CYCLES  : integer := 2000000;
        C_S_AXI_DATA_WIDTH : integer := 32;
        C_S_AXI_ADDR_WIDTH : integer := 4
    );
    port (
        -- User ports
        btn_raw : in  std_logic_vector(3 downto 0);
        irq     : out std_logic;

        -- AXI4-Lite ports
        S_AXI_ACLK    : in  std_logic;
        S_AXI_ARESETN : in  std_logic;

        S_AXI_AWADDR  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
        S_AXI_AWPROT  : in  std_logic_vector(2 downto 0);
        S_AXI_AWVALID : in  std_logic;
        S_AXI_AWREADY : out std_logic;

        S_AXI_WDATA   : in  std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
        S_AXI_WSTRB   : in  std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
        S_AXI_WVALID  : in  std_logic;
        S_AXI_WREADY  : out std_logic;

        S_AXI_BRESP   : out std_logic_vector(1 downto 0);
        S_AXI_BVALID  : out std_logic;
        S_AXI_BREADY  : in  std_logic;

        S_AXI_ARADDR  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
        S_AXI_ARPROT  : in  std_logic_vector(2 downto 0);
        S_AXI_ARVALID : in  std_logic;
        S_AXI_ARREADY : out std_logic;

        S_AXI_RDATA   : out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
        S_AXI_RRESP   : out std_logic_vector(1 downto 0);
        S_AXI_RVALID  : out std_logic;
        S_AXI_RREADY  : in  std_logic
    );
end debounce_ip_v1_0_S_AXI;

architecture arch_imp of debounce_ip_v1_0_S_AXI is

    -- AXI4-Lite signals
    signal axi_awaddr  : std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
    signal axi_awready : std_logic;
    signal axi_wready  : std_logic;
    signal axi_bresp   : std_logic_vector(1 downto 0);
    signal axi_bvalid  : std_logic;

    signal axi_araddr  : std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
    signal axi_arready : std_logic;
    signal axi_rdata   : std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
    signal axi_rresp   : std_logic_vector(1 downto 0);
    signal axi_rvalid  : std_logic;

    -- Register address configuration
    constant ADDR_LSB : integer := 2;
    constant OPT_MEM_ADDR_BITS : integer := 1;

    -- Memory mapped registers
    -- 0x00 CONTROL : [0] = ENABLE, [1] = IRQ_EN (RW, [31:2] reserved = 0)
    -- 0x04 STATE   : [3:0] = btn_state (RO)
    -- 0x08 PRESS   : [3:0] = press event pending flags (RW1C)
    -- 0x0C RELEASE : [3:0] = release event pending flags (RW1C)
    signal slv_reg0 : std_logic_vector(1 downto 0);
    signal slv_reg2 : std_logic_vector(3 downto 0);
    signal slv_reg3 : std_logic_vector(3 downto 0);

    signal slv_reg_rden : std_logic;
    signal slv_reg_wren : std_logic;
    signal reg_data_out : std_logic_vector(31 downto 0);

    signal aw_en : std_logic;

    -- Debounce signals
    signal btn_state     : std_logic_vector(3 downto 0);
    signal press_pulse   : std_logic_vector(3 downto 0);
    signal release_pulse : std_logic_vector(3 downto 0);
signal rst_int : std_logic;

begin
rst_int <= not S_AXI_ARESETN;
    ----------------------------------------------------------------
    -- Debounce core
    ----------------------------------------------------------------
    u_debounce_core : entity work.debounce_core
        generic map (
            DEBOUNCE_CYCLES => C_DEBOUNCE_CYCLES
        )
        port map (
            clk           => S_AXI_ACLK,
            rst           => rst_int,
            enable        => slv_reg0(0),
            btn_raw       => btn_raw,
            btn_state     => btn_state,
            press_pulse   => press_pulse,
            release_pulse => release_pulse
        );

    ----------------------------------------------------------------
    -- IRQ output
    ----------------------------------------------------------------
irq <= slv_reg0(1) and
       (slv_reg2(0) or
        slv_reg2(1) or
        slv_reg2(2) or
        slv_reg2(3) or
        slv_reg3(0) or
        slv_reg3(1) or
        slv_reg3(2) or
        slv_reg3(3));

    ----------------------------------------------------------------
    -- AXI output assignments
    ----------------------------------------------------------------
    S_AXI_AWREADY <= axi_awready;
    S_AXI_WREADY  <= axi_wready;
    S_AXI_BRESP   <= axi_bresp;
    S_AXI_BVALID  <= axi_bvalid;

    S_AXI_ARREADY <= axi_arready;
    S_AXI_RDATA   <= axi_rdata;
    S_AXI_RRESP   <= axi_rresp;
    S_AXI_RVALID  <= axi_rvalid;

    ----------------------------------------------------------------
    -- Write address ready
    ----------------------------------------------------------------
    process(S_AXI_ACLK)
    begin
        if rising_edge(S_AXI_ACLK) then
            if S_AXI_ARESETN = '0' then
                axi_awready <= '0';
                aw_en <= '1';
            else
                if axi_awready = '0' and
                   S_AXI_AWVALID = '1' and
                   S_AXI_WVALID = '1' and
                   aw_en = '1' then

                    axi_awready <= '1';
                    aw_en <= '0';

                elsif S_AXI_BREADY = '1' and axi_bvalid = '1' then
                    aw_en <= '1';
                    axi_awready <= '0';

                else
                    axi_awready <= '0';
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Write address latch
    ----------------------------------------------------------------
    process(S_AXI_ACLK)
    begin
        if rising_edge(S_AXI_ACLK) then
            if S_AXI_ARESETN = '0' then
                axi_awaddr <= (others => '0');
            else
                if axi_awready = '0' and
                   S_AXI_AWVALID = '1' and
                   S_AXI_WVALID = '1' and
                   aw_en = '1' then

                    axi_awaddr <= S_AXI_AWADDR;
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Write data ready
    ----------------------------------------------------------------
    process(S_AXI_ACLK)
    begin
        if rising_edge(S_AXI_ACLK) then
            if S_AXI_ARESETN = '0' then
                axi_wready <= '0';
            else
                if axi_wready = '0' and
                   S_AXI_WVALID = '1' and
                   S_AXI_AWVALID = '1' and
                   aw_en = '1' then

                    axi_wready <= '1';
                else
                    axi_wready <= '0';
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Register write enable
    ----------------------------------------------------------------
    slv_reg_wren <= axi_wready and S_AXI_WVALID and
                    axi_awready and S_AXI_AWVALID;

    ----------------------------------------------------------------
    -- Register write logic
    ----------------------------------------------------------------
    process(S_AXI_ACLK)
        variable loc_addr     : std_logic_vector(1 downto 0);
        variable press_next   : std_logic_vector(3 downto 0);
        variable release_next : std_logic_vector(3 downto 0);
    begin
        if rising_edge(S_AXI_ACLK) then

            if S_AXI_ARESETN = '0' then
                slv_reg0 <= (others => '0');
                slv_reg2 <= (others => '0');
                slv_reg3 <= (others => '0');

            else
                loc_addr := axi_awaddr(3 downto 2);

                -- CONTROL register: 0x00 ([0] = ENABLE, [1] = IRQ_EN)
                if slv_reg_wren = '1' and loc_addr = "00" then
                    if S_AXI_WSTRB(0) = '1' then
                        slv_reg0 <= S_AXI_WDATA(1 downto 0);
                    end if;
                end if;

                -- PRESS register: 0x08
                -- Write 1 to clear pending flags
                press_next := slv_reg2;

                if slv_reg_wren = '1' and loc_addr = "10" then
                    if S_AXI_WSTRB(0) = '1' then
                        press_next :=
                            press_next and not S_AXI_WDATA(3 downto 0);
                    end if;
                end if;

                -- New press event has priority
                press_next := press_next or press_pulse;
                slv_reg2   <= press_next;

                -- RELEASE register: 0x0C
                -- Write 1 to clear pending flags
                release_next := slv_reg3;

                if slv_reg_wren = '1' and loc_addr = "11" then
                    if S_AXI_WSTRB(0) = '1' then
                        release_next :=
                            release_next and not S_AXI_WDATA(3 downto 0);
                    end if;
                end if;

                -- New release event has priority
                release_next := release_next or release_pulse;
                slv_reg3     <= release_next;

            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Write response
    ----------------------------------------------------------------
    process(S_AXI_ACLK)
    begin
        if rising_edge(S_AXI_ACLK) then
            if S_AXI_ARESETN = '0' then
                axi_bvalid <= '0';
                axi_bresp <= "00";
            else
                if axi_awready = '1' and
                   S_AXI_AWVALID = '1' and
                   axi_wready = '1' and
                   S_AXI_WVALID = '1' and
                   axi_bvalid = '0' then

                    axi_bvalid <= '1';
                    axi_bresp <= "00";

                elsif S_AXI_BREADY = '1' and axi_bvalid = '1' then
                    axi_bvalid <= '0';
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Read address ready and latch
    ----------------------------------------------------------------
    process(S_AXI_ACLK)
    begin
        if rising_edge(S_AXI_ACLK) then
            if S_AXI_ARESETN = '0' then
                axi_arready <= '0';
                axi_araddr <= (others => '1');
            else
                if axi_arready = '0' and S_AXI_ARVALID = '1' then
                    axi_arready <= '1';
                    axi_araddr <= S_AXI_ARADDR;
                else
                    axi_arready <= '0';
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Read response valid
    ----------------------------------------------------------------
    process(S_AXI_ACLK)
    begin
        if rising_edge(S_AXI_ACLK) then
            if S_AXI_ARESETN = '0' then
                axi_rvalid <= '0';
                axi_rresp <= "00";
            else
                if axi_arready = '1' and
                   S_AXI_ARVALID = '1' and
                   axi_rvalid = '0' then

                    axi_rvalid <= '1';
                    axi_rresp <= "00";

                elsif axi_rvalid = '1' and S_AXI_RREADY = '1' then
                    axi_rvalid <= '0';
                end if;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Register read enable
    ----------------------------------------------------------------
    slv_reg_rden <= axi_arready and S_AXI_ARVALID and
                    (not axi_rvalid);

    ----------------------------------------------------------------
    -- Register read mux
    ----------------------------------------------------------------
    process(slv_reg0, slv_reg2, slv_reg3,
            btn_state, axi_araddr)
        variable loc_addr : std_logic_vector(1 downto 0);
    begin
        loc_addr := axi_araddr(3 downto 2);

        case loc_addr is
            when "00" =>
                reg_data_out <=
                    (31 downto 2 => '0') & slv_reg0;

            when "01" =>
                reg_data_out <=
                    (31 downto 4 => '0') & btn_state;

            when "10" =>
                reg_data_out <=
                    (31 downto 4 => '0') & slv_reg2;

            when "11" =>
                reg_data_out <=
                    (31 downto 4 => '0') & slv_reg3;

            when others =>
                reg_data_out <= (others => '0');
        end case;
    end process;

    ----------------------------------------------------------------
    -- Read data output register
    ----------------------------------------------------------------
    process(S_AXI_ACLK)
    begin
        if rising_edge(S_AXI_ACLK) then
            if S_AXI_ARESETN = '0' then
                axi_rdata <= (others => '0');
            else
                if slv_reg_rden = '1' then
                    axi_rdata <= reg_data_out;
                end if;
            end if;
        end if;
    end process;

end arch_imp;
