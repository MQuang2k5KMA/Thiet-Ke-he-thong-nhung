
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity debounce_core is
    generic (
        DEBOUNCE_CYCLES : positive := 2000000
    );
    port (
        clk             : in  std_logic;
        rst             : in  std_logic;
        enable          : in  std_logic;

        btn_raw         : in  std_logic_vector(3 downto 0);

        btn_state       : out std_logic_vector(3 downto 0);
        press_pulse     : out std_logic_vector(3 downto 0);
        release_pulse   : out std_logic_vector(3 downto 0)
    );
end debounce_core;

architecture Behavioral of debounce_core is

    type counter_array is array (0 to 3) of
        natural range 0 to DEBOUNCE_CYCLES - 1;

    signal counter : counter_array := (others => 0);

    signal sync_ff1 : std_logic_vector(3 downto 0)
                     := (others => '0');

    signal sync_ff2 : std_logic_vector(3 downto 0)
                     := (others => '0');

    -- Keep 2-FF synchronizer registers packed closely to reduce metastability risk
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of sync_ff1 : signal is "TRUE";
    attribute ASYNC_REG of sync_ff2 : signal is "TRUE";

    signal state_reg : std_logic_vector(3 downto 0)
                       := (others => '0');

    signal press_reg : std_logic_vector(3 downto 0)
                       := (others => '0');

    signal release_reg : std_logic_vector(3 downto 0)
                         := (others => '0');

begin

    btn_state     <= state_reg;
    press_pulse   <= press_reg;
    release_pulse <= release_reg;

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then

                sync_ff1  <= (others => '0');
                sync_ff2  <= (others => '0');
                state_reg <= (others => '0');

                press_reg   <= (others => '0');
                release_reg <= (others => '0');

                counter <= (others => 0);

            else

                sync_ff1 <= btn_raw;
                sync_ff2 <= sync_ff1;

                press_reg   <= (others => '0');
                release_reg <= (others => '0');

                if enable = '0' then

                    counter   <= (others => 0);
                    state_reg <= (others => '0');

                else

                    for i in 0 to 3 loop

                        if sync_ff2(i) = state_reg(i) then

                            counter(i) <= 0;

                        else

                            if counter(i) >= DEBOUNCE_CYCLES - 1 then

                                state_reg(i) <= sync_ff2(i);
                                counter(i) <= 0;

                                if sync_ff2(i) = '1' then
                                    press_reg(i) <= '1';
                                else
                                    release_reg(i) <= '1';
                                end if;

                            elsif DEBOUNCE_CYCLES > 1 then

                                counter(i) <= counter(i) + 1;

                            end if;

                        end if;

                    end loop;

                end if;

            end if;
        end if;
    end process;

end Behavioral;
