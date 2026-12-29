library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.env.all;

entity debounce_core_tb is
end debounce_core_tb;

architecture sim of debounce_core_tb is
    constant CLK_PERIOD      : time     := 10 ns;
    constant TEST_CYCLES     : positive := 5;

    signal clk           : std_logic := '0';
    signal rst           : std_logic := '1';
    signal enable        : std_logic := '0';
    signal btn_raw       : std_logic_vector(3 downto 0) := (others => '0');
    signal btn_state     : std_logic_vector(3 downto 0);
    signal press_pulse   : std_logic_vector(3 downto 0);
    signal release_pulse : std_logic_vector(3 downto 0);

    signal press_count_0   : natural := 0;
    signal press_count_1   : natural := 0;
    signal press_count_2   : natural := 0;
    signal press_count_3   : natural := 0;
    signal release_count_0 : natural := 0;
    signal release_count_1 : natural := 0;
    signal release_count_2 : natural := 0;
    signal release_count_3 : natural := 0;
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.debounce_core
        generic map (
            DEBOUNCE_CYCLES => TEST_CYCLES
        )
        port map (
            clk           => clk,
            rst           => rst,
            enable        => enable,
            btn_raw       => btn_raw,
            btn_state     => btn_state,
            press_pulse   => press_pulse,
            release_pulse => release_pulse
        );

    -- Count the one-clock event pulses so the stimulus can check that
    -- bouncing did not create extra events.
    count_events : process
        variable p0 : natural := 0;
        variable p1 : natural := 0;
        variable p2 : natural := 0;
        variable p3 : natural := 0;
        variable r0 : natural := 0;
        variable r1 : natural := 0;
        variable r2 : natural := 0;
        variable r3 : natural := 0;
    begin
        loop
            wait until rising_edge(clk);
            wait for 1 ns;

            if press_pulse(0) = '1' then p0 := p0 + 1; end if;
            if press_pulse(1) = '1' then p1 := p1 + 1; end if;
            if press_pulse(2) = '1' then p2 := p2 + 1; end if;
            if press_pulse(3) = '1' then p3 := p3 + 1; end if;

            if release_pulse(0) = '1' then r0 := r0 + 1; end if;
            if release_pulse(1) = '1' then r1 := r1 + 1; end if;
            if release_pulse(2) = '1' then r2 := r2 + 1; end if;
            if release_pulse(3) = '1' then r3 := r3 + 1; end if;

            press_count_0   <= p0;
            press_count_1   <= p1;
            press_count_2   <= p2;
            press_count_3   <= p3;
            release_count_0 <= r0;
            release_count_1 <= r1;
            release_count_2 <= r2;
            release_count_3 <= r3;
        end loop;
    end process;

    stimulus : process
        procedure wait_cycles(constant count : in positive) is
        begin
            for i in 1 to count loop
                wait until rising_edge(clk);
                wait for 2 ns;
            end loop;
        end procedure;
    begin
        report "Starting debounce_core testbench" severity note;

        -- Reset and verify the idle state.
        wait_cycles(3);
        rst <= '0';
        enable <= '1';
        wait_cycles(3);
        assert btn_state = "0000"
            report "Reset/idle state is not zero" severity error;

        -- A short BTN0 bounce must not produce a stable state or event.
        wait until falling_edge(clk);
        btn_raw <= "0001";
        wait_cycles(2);
        wait until falling_edge(clk);
        btn_raw <= "0000";
        wait_cycles(TEST_CYCLES + 5);
        assert btn_state = "0000"
            report "BTN0 bounce changed the stable state" severity error;
        assert press_count_0 = 0 and release_count_0 = 0
            report "BTN0 bounce generated a false event" severity error;
        report "PASS: short bounce rejected" severity note;

        -- Stable BTN0 press and release.
        wait until falling_edge(clk);
        btn_raw <= "0001";
        wait_cycles(TEST_CYCLES + 5);
        assert btn_state = "0001"
            report "BTN0 stable press was not detected" severity error;
        assert press_count_0 = 1 and release_count_0 = 0
            report "BTN0 press event count is incorrect" severity error;
        report "PASS: BTN0 press" severity note;

        wait until falling_edge(clk);
        btn_raw <= "0000";
        wait_cycles(TEST_CYCLES + 5);
        assert btn_state = "0000"
            report "BTN0 stable release was not detected" severity error;
        assert press_count_0 = 1 and release_count_0 = 1
            report "BTN0 release event count is incorrect" severity error;
        report "PASS: BTN0 release" severity note;

        -- All other buttons pressed together, then released together.
        wait until falling_edge(clk);
        btn_raw <= "1110";
        wait_cycles(TEST_CYCLES + 5);
        assert btn_state = "1110"
            report "Simultaneous BTN1-BTN3 press was not detected" severity error;
        assert press_count_1 = 1 and press_count_2 = 1 and press_count_3 = 1
            report "Simultaneous press event counts are incorrect" severity error;
        report "PASS: simultaneous BTN1-BTN3 press" severity note;

        wait until falling_edge(clk);
        btn_raw <= "0000";
        wait_cycles(TEST_CYCLES + 5);
        assert btn_state = "0000"
            report "Simultaneous BTN1-BTN3 release was not detected" severity error;
        assert release_count_1 = 1 and release_count_2 = 1 and release_count_3 = 1
            report "Simultaneous release event counts are incorrect" severity error;
        report "PASS: simultaneous BTN1-BTN3 release" severity note;

        -- Confirm disabling clears the state and does not leave event pulses.
        wait until falling_edge(clk);
        btn_raw <= "1111";
        wait_cycles(TEST_CYCLES + 5);
        assert btn_state = "1111"
            report "All-button press was not detected" severity error;
        enable <= '0';
        wait_cycles(2);
        assert btn_state = "0000"
            report "Disabling debounce did not clear the state" severity error;
        assert press_pulse = "0000" and release_pulse = "0000"
            report "Event pulse remained asserted while disabled" severity error;

        report "PASS: debounce_core tests completed" severity note;
        stop;
    end process;
end sim;



