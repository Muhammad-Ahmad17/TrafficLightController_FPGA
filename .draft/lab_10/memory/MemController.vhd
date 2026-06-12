library ieee;
use ieee.std_logic_1164.all;

entity MemController is
    port(
        Clock  : in  std_logic;
        Reset  : in  std_logic;
        mem    : in  std_logic;
        rw     : in  std_logic;
        burst  : in  std_logic;
        oe     : out std_logic;
        we     : out std_logic;-- moore(write enable)
        we_me  : out std_logic -- mealy(write enable)
    );
end MemController;

architecture bhv of MemController is
    type state_type is (idle, read1, read2, read3, read4, write);
    signal current_state, next_state : state_type;
begin
    process(Clock, Reset)
    begin
        if Reset = '1' then
            current_state <= idle;
        elsif (Clock'event and Clock = '1') then
            current_state <= next_state;
        end if;
    end process;

    process(current_state, mem, rw, burst)
    begin
        case current_state is
            when idle =>
                if mem = '1' and rw = '1' then
                    next_state <= read1;
                elsif mem = '1' and rw = '0' then
                    next_state <= write;
                else
                    next_state <= idle;
                end if;
            when read1 =>
                if burst = '1' then next_state <= read2;
                else next_state <= idle;
                end if;
            when read2 => next_state <= read3;
            when read3 => next_state <= read4;
            when read4 => next_state <= idle;
            when write => next_state <= idle;
        end case;
    end process;

    process(current_state, mem, rw)
    begin
        oe <= '0'; we <= '0'; we_me <= '0';
        case current_state is
            when idle =>
                if mem = '1' and rw = '0' then
                    we_me <= '1';
                end if;
            when read1 | read2 | read3 | read4 => oe <= '1';
            when write => we <= '1';
        end case;
    end process;
end bhv;