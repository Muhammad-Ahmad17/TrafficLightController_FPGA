library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.std_logic_unsigned.all;
use WORK.myTrafficCompo.ALL;

entity top_level is
    generic(
        clk_divisor : integer := 50000000
    );
    port(
        CLOCK_50 : in  std_logic;
        Reset    : in  std_logic;
        KEY      : in  std_logic_vector(1 downto 0);
        SW       : in  std_logic_vector(7 downto 0);
        LEDR     : out std_logic_vector(9 downto 0);
        HEX0     : out std_logic_vector(6 downto 0);
        HEX1     : out std_logic_vector(6 downto 0);
        HEX2     : out std_logic_vector(6 downto 0)
    );
end top_level;

architecture bhv of top_level is
    signal clk_counter    : integer range 0 to clk_divisor - 1;
    signal sig_tick       : std_logic;
    signal sw_toggle      : std_logic;
    signal sig_write      : std_logic;
    signal sig_write_addr : std_logic_vector(3 downto 0);
    signal sig_data_in    : std_logic_vector(31 downto 0);
    signal sig_read       : std_logic;
    signal sig_read_addr  : std_logic_vector(3 downto 0);
    signal sig_data_out   : std_logic_vector(31 downto 0);
    signal sig_ns         : std_logic_vector(2 downto 0);
    signal sig_ew         : std_logic_vector(2 downto 0);
    signal sig_walk       : std_logic;
    signal sig_pending    : std_logic;
    signal sig_emerg      : std_logic;
    signal sig_count      : std_logic_vector(3 downto 0);
    signal sig_state      : std_logic_vector(2 downto 0);
    signal sig_state_digit: std_logic_vector(3 downto 0);
    signal sig_ones       : std_logic_vector(3 downto 0);
    signal sig_tens       : std_logic_vector(3 downto 0);
begin
    sig_ones        <= sig_count(3 downto 0);
    sig_tens        <= "0000" when sig_count <= "1001" else "0001";
    sig_state_digit <= '0' & sig_state;

    LEDR(2 downto 0) <= sig_ns;
    LEDR(5 downto 3) <= sig_ew;
    LEDR(6)          <= sig_walk;
    LEDR(7)          <= sig_pending;
    LEDR(8)          <= '0';
    LEDR(9)          <= sig_emerg;

--  clk_divisor (inline)
    process(CLOCK_50, Reset)
    begin
        if Reset = '1' then
            clk_counter <= 0;
            sig_tick    <= '0';
        elsif rising_edge(CLOCK_50) then
            sig_tick <= '0';
            if clk_counter = clk_divisor - 1 then
                clk_counter <= 0;
                sig_tick    <= '1';
            else
                clk_counter <= clk_counter + 1;
            end if;
        end if;
    end process;
--

--  switch loader (inline)
    sig_write <= '1';
    process(CLOCK_50, Reset)
    begin
        if Reset = '1' then
            sw_toggle      <= '0';
            sig_write_addr <= "0000";
            sig_data_in    <= (others => '0');
        elsif rising_edge(CLOCK_50) then
            if sw_toggle = '0' then
                sig_write_addr <= "0000";
                sig_data_in    <= "0000000000000000000000000000" & SW(3 downto 0);
            else
                sig_write_addr <= "0001";
                sig_data_in    <= "0000000000000000000000000000" & SW(7 downto 4);
            end if;
            sw_toggle <= not sw_toggle;
        end if;
    end process;
--

    U1: SRAM port map (
        Clock      => CLOCK_50,
        Enable     => '1',
        Read       => sig_read,
        Write      => sig_write,
        Read_Addr  => sig_read_addr,
        Write_Addr => sig_write_addr,
        Data_in    => sig_data_in,
        Data_out   => sig_data_out
    );

    U2: TrafficController port map (
        Clock        => CLOCK_50,
        Reset        => Reset,
        tick         => sig_tick,
        KEY_ped      => KEY(0),
        KEY_emerg    => KEY(1),
        green_time   => sig_data_out,
        Read         => sig_read,
        Read_Addr    => sig_read_addr,
        ns_lights    => sig_ns,
        ew_lights    => sig_ew,
        ped_walk     => sig_walk,
        ped_pending  => sig_pending,
        emerg_active => sig_emerg,
        count_out    => sig_count,
        state_code   => sig_state
    );

    U3: sevenSeg port map (
        digit => sig_ones,
        seg   => HEX0
    );

    U4: sevenSeg port map (
        digit => sig_tens,
        seg   => HEX1
    );

    U5: sevenSeg port map (
        digit => sig_state_digit,
        seg   => HEX2
    );

end bhv;

-- NOTES:
-- Why: This is the board-facing top entity. Quartus uses it as the design root for pin assignment on the DE-2.
-- What: Both clock division and switch loading are now inline processes (no separate modules for them).
--      Clock divider counts to (clk_divisor-1) then pulses sig_tick for one cycle.
--      Switch loader alternates each clock: addr 0 <= SW[3:0] (NS), addr 1 <= SW[7:4] (EW).
--      Instantiated components:
--      U1 SRAM             - stores NS/EW green durations (unchanged from lab_10)
--      U2 TrafficController - 8-state HLSM; reads green_time from SRAM, drives lights and status LEDs
--      U3-U5 sevenSeg      - decode countdown (HEX1:HEX0) and state code (HEX2) for the displays
--      LEDR mapping: [2:0]=NS G/Y/R, [5:3]=EW G/Y/R, [6]=walk, [7]=pending, [9]=emergency
--      clk_divisor generic lets the testbench run fast; use 50_000_000 on the actual board.
