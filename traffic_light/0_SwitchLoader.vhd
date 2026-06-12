library ieee;
use ieee.std_logic_1164.all;

entity SwitchLoader is
    port(
        Clock      : in  std_logic;
        Reset      : in  std_logic;
        SW         : in  std_logic_vector(7 downto 0);
        Write      : out std_logic;
        Write_Addr : out std_logic_vector(3 downto 0);
        Data_in    : out std_logic_vector(31 downto 0)
    );
end SwitchLoader;

architecture bhv of SwitchLoader is
    signal toggle : std_logic;
begin
    Write <= '1';

    process(Clock, Reset)
    begin
        if Reset = '1' then
            toggle     <= '0';
            Write_Addr <= "0000";
            Data_in    <= (others => '0');
        elsif rising_edge(Clock) then
            if toggle = '0' then
                Write_Addr <= "0000";
                Data_in    <= "0000000000000000000000000000" & SW(3 downto 0);
            else
                Write_Addr <= "0001";
                Data_in    <= "0000000000000000000000000000" & SW(7 downto 4);
            end if;
            toggle <= not toggle;
        end if;
    end process;
end bhv;

-- NOTES:
-- Why: Green durations must be changeable at runtime via slide switches without reprogramming the FPGA.
-- What: Every clock cycle, this block writes one switch nibble into SRAM. It alternates each cycle:
--      addr 0 <= SW[3:0] (NS green seconds), addr 1 <= SW[7:4] (EW green seconds).
--      Write is always enabled so the FSM always reads the latest switch values from memory.
