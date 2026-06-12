library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.env.all;

entity tb_top_level is
end tb_top_level;

architecture bhv of tb_top_level is
    constant CLK_PERIOD  : time    := 20 ns;
    constant CLK_DIVISOR : integer := 10;

    signal CLOCK_50 : std_logic := '0';
    signal Reset    : std_logic := '1';
    signal KEY      : std_logic_vector(1 downto 0) := "11";
    signal SW       : std_logic_vector(7 downto 0) := "10000101";
    signal LEDR     : std_logic_vector(9 downto 0);
    signal HEX0     : std_logic_vector(6 downto 0);
    signal HEX1     : std_logic_vector(6 downto 0);
    signal HEX2     : std_logic_vector(6 downto 0);

    component top_level is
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
    end component;

    procedure wait_cycles(n : integer) is
    begin
        for i in 1 to n loop
            wait until rising_edge(CLOCK_50);
        end loop;
    end procedure;

    procedure wait_tick is
    begin
        wait_cycles(CLK_DIVISOR);
    end procedure;

    procedure wait_phase_seconds(n : integer) is
    begin
        for i in 1 to n loop
            wait_tick;
        end loop;
    end procedure;

    procedure assert_true(cond : boolean; msg : string) is
    begin
        if not cond then
            report "FAIL: " & msg severity failure;
        else
            report "PASS: " & msg;
        end if;
    end procedure;

    impure function is_ns_green return boolean is
    begin
        return LEDR(0) = '1' and LEDR(1) = '0' and LEDR(2) = '0';
    end function;

    impure function is_ns_yellow return boolean is
    begin
        return LEDR(0) = '0' and LEDR(1) = '1' and LEDR(2) = '0';
    end function;

    impure function is_ew_green return boolean is
    begin
        return LEDR(3) = '1' and LEDR(4) = '0' and LEDR(5) = '0';
    end function;

    impure function is_ew_yellow return boolean is
    begin
        return LEDR(3) = '0' and LEDR(4) = '1' and LEDR(5) = '0';
    end function;

    impure function is_all_red return boolean is
    begin
        return LEDR(2 downto 0) = "100" and LEDR(5 downto 3) = "100" and LEDR(6) = '0';
    end function;

    impure function is_ped_walk return boolean is
    begin
        return LEDR(6) = '1' and LEDR(2 downto 0) = "100" and LEDR(5 downto 3) = "100";
    end function;

    procedure init_run is
    begin
        wait_tick;
        wait_cycles(2);
    end procedure;

begin
    UUT: top_level
        generic map (clk_divisor => CLK_DIVISOR)
        port map (
            CLOCK_50 => CLOCK_50,
            Reset    => Reset,
            KEY      => KEY,
            SW       => SW,
            LEDR     => LEDR,
            HEX0     => HEX0,
            HEX1     => HEX1,
            HEX2     => HEX2
        );

    CLOCK_50 <= not CLOCK_50 after CLK_PERIOD / 2;

    stim : process
    begin
        report "=== Scenario 1: Reset and normal cycle (NS=5, EW=8) ===";
        Reset <= '1';
        KEY   <= "11";
        SW    <= "10000101";
        wait_cycles(20);
        Reset <= '0';
        init_run;

        assert_true(is_ns_green, "Enter NS green after reset");
        wait_phase_seconds(5);
        assert_true(is_ns_yellow, "NS green lasts 5 seconds");

        wait_phase_seconds(3);
        assert_true(is_all_red, "NS yellow lasts 3 seconds");

        wait_phase_seconds(2);
        assert_true(is_ew_green, "First all-red lasts 2 seconds");

        wait_phase_seconds(8);
        assert_true(is_ew_yellow, "EW green lasts 8 seconds (independent timing)");

        report "=== Scenario 2: Runtime reprogramming ===";
        Reset <= '1';
        SW    <= "00100101";
        wait_cycles(10);
        Reset <= '0';
        init_run;
        assert_true(is_ns_green, "NS green starts with duration 5");

        wait_phase_seconds(2);
        SW <= "00100011";
        wait_phase_seconds(2);
        assert_true(is_ns_green, "Current NS green finishes old duration before leaving");

        wait_phase_seconds(1);
        assert_true(is_ns_yellow, "NS yellow follows completed green");

        wait_phase_seconds(3);
        wait_phase_seconds(2);
        wait_phase_seconds(2);
        wait_phase_seconds(3);
        wait_phase_seconds(2);

        assert_true(is_ns_green, "Return to NS green after EW phase");
        wait_phase_seconds(3);
        assert_true(is_ns_yellow, "Next NS green uses new SW value 3");

        report "=== Scenario 3: Pedestrian request ===";
        Reset <= '1';
        SW    <= "00000101";
        wait_cycles(10);
        Reset <= '0';
        init_run;
        assert_true(is_ns_green, "NS green active");

        KEY(0) <= '0';
        wait_cycles(2);
        KEY(0) <= '1';
        assert_true(LEDR(7) = '1', "Pedestrian pending LED set immediately");
        assert_true(is_ns_green, "NS green not interrupted by pedestrian request");

        wait_phase_seconds(5);
        wait_phase_seconds(3);
        wait_phase_seconds(2);

        assert_true(is_ped_walk, "Pedestrian walk served at next all-red window");
        assert_true(LEDR(7) = '0', "Pending LED cleared when walk starts");

        wait_phase_seconds(6);
        wait_phase_seconds(2);
        assert_true(is_ns_green, "Resume normal cycle after pedestrian service");

        report "=== Scenario 4: Emergency override ===";
        Reset <= '1';
        SW    <= "00001010";
        wait_cycles(10);
        Reset <= '0';
        init_run;
        wait_phase_seconds(3);

        KEY(1) <= '0';
        wait_cycles(3);
        assert_true(is_all_red, "Emergency forces all-red outputs");
        assert_true(LEDR(9) = '1', "Emergency active LED on");

        KEY(1) <= '1';
        wait_cycles(2);
        assert_true(is_ns_green, "Resume NS green after emergency release");
        assert_true(LEDR(9) = '0', "Emergency active LED off");

        report "=== Scenario 5: Zero guard on green switches ===";
        Reset <= '1';
        SW    <= "00000000";
        wait_cycles(10);
        Reset <= '0';
        init_run;
        assert_true(is_ns_green, "NS green active with SW=0");

        wait_phase_seconds(1);
        assert_true(is_ns_yellow, "Zero SW nibble clamps green to 1 second");

        report "=== ALL TEST SCENARIOS PASSED ===";
        finish(0);
        wait;
    end process;

end bhv;

-- NOTES:
-- Why: Verifies all design requirements in simulation before loading the design onto the DE-2 board.
-- What: Instantiates top_level with clk_divisor = 10 so one "second" equals 10 clock cycles (fast sim).
--      Five test scenarios run in order:
--        1) Normal cycle       - NS=5 s, EW=8 s, fixed yellow/all-red timings
--        2) Runtime reprogram  - change SW mid-green; current phase keeps old value, next green uses new value
--        3) Pedestrian request - KEY(0) latches pending LED immediately; walk served at next all-red window
--        4) Emergency override - KEY(1) forces all-red outputs without changing FSM state; resumes on release
--        5) Zero guard         - SW nibble of 0 clamps green to 1 second minimum
--      Calls finish(0) at the end to stop ModelSim cleanly after all assertions pass.
