library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity clkDivider is
    generic(
        divisor : integer := 50000000
    );
    port(
        Clock : in  std_logic;
        Reset : in  std_logic;
        tick  : out std_logic
    );
end clkDivider;

architecture bhv of clkDivider is
    signal counter : integer range 0 to divisor - 1;
begin
    process(Clock, Reset)
    begin
        if Reset = '1' then
            counter <= 0;
            tick      <= '0';
        elsif rising_edge(Clock) then
            tick <= '0';
            if counter = divisor - 1 then
                counter <= 0;
                tick      <= '1';
            else
                counter <= counter + 1;
            end if;
        end if;
    end process;
end bhv;

-- NOTES:
-- Why: The DE-2 clock is 50 MHz, but the traffic light counts in seconds. We need a 1 Hz tick.
-- What: A counter runs from 0 to (divisor - 1). When it wraps, tick goes high for one clock cycle.
--      Default divisor = 50_000_000 for the board. The testbench uses a smaller value so simulation runs fast.
