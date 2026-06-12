library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use WORK.myMemCompo.ALL;          

entity top_level is
    port(
        Clock      : in  std_logic;
        Reset      : in  std_logic;
        mem        : in  std_logic;
        rw         : in  std_logic;
        burst      : in  std_logic;
        Write_Addr : in  std_logic_vector(3 downto 0);
        Read_Addr  : in  std_logic_vector(3 downto 0);
        Data_in    : in  std_logic_vector(31 downto 0);
        Data_out   : out std_logic_vector(31 downto 0);
        oe         : out std_logic;
        we         : out std_logic;
        we_me      : out std_logic
    );
end top_level;

architecture bhv of top_level is

    -- internal wires (same as your and_out, or_out, nand_out signals)
    signal sig_oe  : std_logic;
    signal sig_we  : std_logic;

begin
    -- U1: FSM controller (same pattern as your U1: andGate port map)
    U1: MemController port map (
        Clock  => Clock,
        Reset  => Reset,
        mem    => mem,
        rw     => rw,
        burst  => burst,
        oe     => sig_oe,
        we     => sig_we,
        we_me  => we_me
    );

    -- U2: RAM storage
    U2: SRAM port map (
        Clock      => Clock,
        Enable     => '1',      -- hardcoding 1
        Read       => sig_oe,    -- controller drives RAM Read
        Write      => sig_we,    -- controller drives RAM Write
        Read_Addr  => Read_Addr,
        Write_Addr => Write_Addr,
        Data_in    => Data_in,
        Data_out   => Data_out
    );

    -- expose internal wires to top ports (for observation)
    oe <= sig_oe;
    we <= sig_we;

end bhv;