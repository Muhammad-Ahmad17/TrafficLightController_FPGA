library ieee;
use ieee.std_logic_1164.all;

entity sevenSeg is
    port(
        digit : in  std_logic_vector(3 downto 0);
        seg   : out std_logic_vector(6 downto 0)
    );
end sevenSeg;

architecture bhv of sevenSeg is
begin
    process(digit)
    begin
        -- seg(6 downto 0) = g,f,e,d,c,b,a   active-low: '0' = segment ON
        case digit is
            when "0000" => seg <= "1000000"; -- 0: a,b,c,d,e,f ON
            when "0001" => seg <= "1111001"; -- 1: b,c ON
            when "0010" => seg <= "0100100"; -- 2: a,b,d,e,g ON
            when "0011" => seg <= "0110000"; -- 3: a,b,c,d,g ON
            when "0100" => seg <= "0011001"; -- 4: b,c,f,g ON
            when "0101" => seg <= "0010010"; -- 5: a,c,d,f,g ON
            when "0110" => seg <= "0000010"; -- 6: a,c,d,e,f,g ON
            when "0111" => seg <= "1111000"; -- 7: a,b,c ON
            when "1000" => seg <= "0000000"; -- 8: all ON
            when "1001" => seg <= "0010000"; -- 9: a,b,c,d,f,g ON
            when others => seg <= "1111111"; -- blank (all OFF)
        end case;
    end process;
end bhv;

-- NOTES:
-- Why: The DE-2 7-segment displays need active-low segment patterns, not raw binary values.
-- What: A lookup table converts a 4-bit digit (0-9) into the 7-segment code for the DE-2 board.
--      top_level uses three instances: HEX0 = countdown ones, HEX1 = countdown tens, HEX2 = state code.
