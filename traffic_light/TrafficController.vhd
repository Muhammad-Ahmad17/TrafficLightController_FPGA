library ieee;                           -- standard IEEE library
use ieee.std_logic_1164.all;            -- std_logic, std_logic_vector types
use ieee.std_logic_unsigned.all;        -- allows count - 1 on std_logic_vector

entity TrafficController is
    port(
        Clock        : in  std_logic;                       -- 50 MHz board clock
        Reset        : in  std_logic;                       -- active-high reset, returns FSM to NS green
        tick         : in  std_logic;                       -- 1 Hz pulse from clkDivider; one tick = one second
        KEY_ped      : in  std_logic;                       -- pedestrian request button, active-low (DE-2 KEY0)
        KEY_emerg    : in  std_logic;                       -- emergency override button, active-low (DE-2 KEY1)
        green_time   : in  std_logic_vector(31 downto 0);  -- current SRAM Data_out; bits[3:0] = green seconds
        Read         : out std_logic;                       -- SRAM read-enable; held '1' permanently
        Read_Addr    : out std_logic_vector(3 downto 0);   -- SRAM address to prefetch next green duration
        ns_lights    : out std_logic_vector(2 downto 0);   -- NS signal: bit0=green, bit1=yellow, bit2=red
        ew_lights    : out std_logic_vector(2 downto 0);   -- EW signal: bit0=green, bit1=yellow, bit2=red
        ped_walk     : out std_logic;                       -- '1' while pedestrian walk phase is active
        ped_pending  : out std_logic;                       -- '1' after KEY0 pressed, cleared when walk starts
        emerg_active : out std_logic;                       -- '1' while KEY1 is held down
        count_out    : out std_logic_vector(3 downto 0);   -- remaining seconds of current phase for HEX display
        state_code   : out std_logic_vector(2 downto 0)    -- 3-bit state number shown on HEX2 (0-7)
    );
end TrafficController;

architecture bhv of TrafficController is
    type state_type is (                -- all 8 FSM states
        st_ns_green, st_ns_yellow, st_all_red_1,   -- NS road phases + first all-red window
        st_ew_green, st_ew_yellow, st_all_red_2,   -- EW road phases + second all-red window
        st_ped_walk, st_ped_clear                   -- pedestrian walk + all-red clearance after walk
    );
    signal current_state, next_state : state_type;          -- registered state and combinational next state
    signal count   : std_logic_vector(3 downto 0);          -- countdown register; decrements once per tick
    signal ped_req : std_logic;                             -- latched pedestrian request flag
begin

    -- Process 1: state register + countdown + pedestrian latch (clocked)
    process(Clock, Reset)
    begin
	 
        if Reset = '1' then                                 -- synchronous reset: go to NS green
            current_state <= st_ns_green;                   -- start at NS green on reset
            count         <= (others => '0');               -- count starts at 0; first tick reloads it
            ped_req       <= '0';                           -- no pedestrian request pending
				
        elsif rising_edge(Clock) then                       -- rising clock edge
		  
            if KEY_ped = '0' then                           -- KEY0 pressed (active-low)
                ped_req <= '1';                             -- latch request; stays set until walk phase starts
            end if;
-- 1s clk
            if tick = '1' then                              -- only act once per second
				
                if count = "0001" then                      -- last second of current phase
					 
                    current_state <= next_state;            -- advance to next state
						  
                    if next_state = st_ped_walk then        -- about to enter pedestrian walk
                        ped_req <= '0';                     -- clear the latch now that request is being served
                    end if;
						  
                    case next_state is                      -- load countdown for the incoming state
						  
                        when st_ns_green | st_ew_green =>   -- green phase duration comes from slide switches 
                            if green_time(3 downto 0) = "0000" then  -- SW nibble is 0
                                count <= "0001";            -- clamp to 1 second minimum (safety guard)
                            else
                                count <= green_time(3 downto 0);     -- use switch value directly (1-15 seconds)
                            end if;
									 
                        when st_ns_yellow | st_ew_yellow => -- yellow always 3 seconds (safety constant)
                            count <= "0011";
									 
                        when st_all_red_1 | st_all_red_2 | st_ped_clear =>  -- all-red always 2 seconds
                            count <= "0010";
									 
                        when st_ped_walk =>                 -- pedestrian walk always 6 seconds
                            count <= "0110";
									 
                    end case;
						  
                elsif count = "0000" then    -- count is 0 only on the very first tick after reset
                    
						  case current_state is    -- reload count for whichever state we woke up in
                        
								when st_ns_green | st_ew_green =>   -- same zero-guard and switch-read logic as above
                            if green_time(3 downto 0) = "0000" then
                                count <= "0001";
                            else
                                count <= green_time(3 downto 0);
                            end if;
									 
                        when st_ns_yellow | st_ew_yellow =>
                            count <= "0011";
									 
                        when st_all_red_1 | st_all_red_2 | st_ped_clear =>
                            count <= "0010";
									 
                        when st_ped_walk =>
                            count <= "0110";
									 
                    end case;
						  
                else
					 
                    count <= count - 1;                     -- normal case: decrement by 1 each second
                
					 end if;
            end if;
-- 1s clk
        end if;
    end process;

    -- Process 2: next-state logic (combinational)
    process(current_state, ped_req)
    begin
        next_state <= current_state;           -- default: stay in current state (no unintended latches)
		  
        case current_state is
		  
            when st_ns_green  =>
					next_state <= st_ns_yellow;    -- NS green always goes to NS yellow
				
				when st_ns_yellow =>
					next_state <= st_all_red_1;    -- NS yellow always goes to first all-red
           
				when st_all_red_1 =>                -- first all-red: check for pedestrian request
                
					 if ped_req = '1' then
                    next_state <= st_ped_walk;              -- pedestrian was waiting; serve the request now
                else
                    next_state <= st_ew_green;              -- no request; proceed to EW green
                end if;
					 
            when st_ew_green  => 
					next_state <= st_ew_yellow;    -- EW green always goes to EW yellow
            
				when st_ew_yellow => 
					next_state <= st_all_red_2;    -- EW yellow always goes to second all-red
            
				when st_all_red_2 =>               -- second all-red: check for pedestrian request
                if ped_req = '1' then
                    next_state <= st_ped_walk;              -- pedestrian was waiting; serve the request now
                else
                    next_state <= st_ns_green;            -- no request; return to NS green (full cycle restart)
                end if;
					 
            when st_ped_walk  =>
					next_state <= st_ped_clear;    -- after walk, go to all-red clearance
					
            when st_ped_clear =>
					next_state <= st_ns_green;     -- clearance done; return to NS green
        end case;
    end process;

    -- Process 3: output logic (combinational)
    process(current_state, ped_req, KEY_emerg, count)
    begin
        
		  Read         <= '1';                                -- SRAM read is always enabled
        Read_Addr    <= "0000";                             -- default: point at NS green duration (addr 0)
        ns_lights    <= "100";                              -- default: NS red
        ew_lights    <= "100";                              -- default: EW red
        ped_walk     <= '0';                                -- default: walk signal off
        ped_pending  <= ped_req;                           -- mirror ped_req directly to pending LED at all times
        emerg_active <= '0';                                -- default: no emergency
        count_out    <= count;                              -- always show current countdown on HEX display
        state_code   <= "000";                              -- default state code (overridden below)

        case current_state is               
		  -- set state code and prefetch Read_Addr for next green
		  
            when st_ns_green  => 
					state_code <= "000"; 
					Read_Addr <= "0000";  
				-- NS green; keep reading NS addr (stays ready)
				
				
            when st_ns_yellow => 
					state_code <= "001";	
					Read_Addr <= "0001";  
					-- prefetch EW duration while yellow runs
					
					
            when st_all_red_1 =>
					state_code <= "010"; 	
					Read_Addr <= "0001";  
					-- prefetch EW duration during all-red
					
					
            when st_ew_green  => 
					state_code <= "011"; 
					Read_Addr <= "0001";  
					-- EW green; keep reading EW addr
            
				
				when st_ew_yellow => 	
					state_code <= "100";
					Read_Addr <= "0000"; 
					-- prefetch NS duration while yellow runs
					
					
            when st_all_red_2 => 
					state_code <= "101"; 	
					Read_Addr <= "0000";  
					-- prefetch NS duration during all-red
					
					
            when st_ped_walk  => 
					state_code <= "110"; 
					Read_Addr <= "0000";  
					-- walk phase; pre-aim at NS for after
					
					
            when st_ped_clear =>
					state_code <= "111"; 
					Read_Addr <= "0000";  
					-- clearance; pre-aim at NS
					
					
        end case;

        if KEY_emerg = '0' then    -- KEY1 held down (active-low): emergency override
            ns_lights    <= "100";                          -- force NS red regardless of FSM state
            ew_lights    <= "100";                          -- force EW red regardless of FSM state
            ped_walk     <= '0';                            -- kill walk signal during emergency
            emerg_active <= '1';                            -- light the emergency indicator LED
        else                                                -- normal operation: let FSM drive the lights
            case current_state is
				
                when st_ns_green  => ns_lights <= "001"; ew_lights <= "100";  -- NS green,  EW red
                when st_ns_yellow => ns_lights <= "010"; ew_lights <= "100";  -- NS yellow, EW red
                when st_all_red_1 => ns_lights <= "100"; ew_lights <= "100";  -- both red (clearance)
                when st_ew_green  => ns_lights <= "100"; ew_lights <= "001";  -- NS red,    EW green
                when st_ew_yellow => ns_lights <= "100"; ew_lights <= "010";  -- NS red,    EW yellow
                when st_all_red_2 => ns_lights <= "100"; ew_lights <= "100";  -- both red (clearance)
                when st_ped_walk  => ns_lights <= "100"; ew_lights <= "100"; ped_walk <= '1';  
					 -- all red + walk on
                when st_ped_clear => ns_lights <= "100"; ew_lights <= "100";  -- both red (post-walk clearance)
					 
            end case;
        end if;
		  

    end process;

end bhv;

-- NOTES:
-- Why: This is the core HLSM. It controls the full intersection cycle, pedestrian logic, and emergency override.
-- What: Exactly 3 processes, same style as MemController from lab_10 (no helper functions):
--      1) Clocked process  - state register, countdown timer, pedestrian request latch (KEY_ped active-low).
--         On each 1 Hz tick the count decrements; at 1 it transitions to next_state and reloads the timer
--         inline using a case statement. Green phases load green_time(3:0) from SRAM (clamped to 1 if zero);
--         yellow=3s, all-red=2s, walk=6s are hardcoded literals. count=0 handles the first tick after reset.
--      2) Next-state process - combinational transitions. all_red_1/all_red_2 branch to ped_walk if ped_req=1.
--      3) Output process     - drives all outputs. Defaults set first, then case overrides per state.
--         Emergency (KEY_emerg active-low) forces all-red and emerg LED here only; state/count untouched.
--         Read_Addr prefetches the next green duration from SRAM during yellow/all-red phases.
