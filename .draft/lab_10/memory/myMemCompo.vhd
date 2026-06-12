library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

package myMemCompo is

    -- SRAM 
    component SRAM is
        generic(
            width : integer := 32;
            depth : integer := 16;
            addr  : integer := 4
        );
        port(
            Clock      : in  std_logic;
            Enable     : in  std_logic;
            Read       : in  std_logic;
            Write      : in  std_logic;
            Read_Addr  : in  std_logic_vector(3 downto 0);
            Write_Addr : in  std_logic_vector(3 downto 0);
            Data_in    : in  std_logic_vector(31 downto 0);
            Data_out   : out std_logic_vector(31 downto 0)
        );
    end component;

    -- MemController 
    component MemController is
        port(
            Clock  : in  std_logic;
            Reset  : in  std_logic;
            mem    : in  std_logic;
            rw     : in  std_logic;
            burst  : in  std_logic;
            oe     : out std_logic;
            we     : out std_logic;
            we_me  : out std_logic
        );
    end component;

end myMemCompo;