-- framebuffer_ram.vhd
-- Group B4, Retro Game Console. Owner: Iko.
-- Status: PORTS ONLY (v1).
--
-- 320 x 240 pixels, 1 byte per pixel (RGB332) = 76,800 bytes,
-- stored as 19,200 words of 32 bits (4 pixels per word).
-- True dual-port block RAM, one port per clock domain, so the two clocks
-- never touch the same register (this is our clock-crossing solution):
--   Port A: AXI side (100 MHz), write with byte enables, optional read
--   Port B: pixel side (25 MHz), read only
-- Write it so Vivado infers block RAM (see UG901, "RAM HDL coding techniques").

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity framebuffer_ram is
  generic (
    DEPTH_WORDS : natural := 19200;   -- 76,800 bytes / 4
    ADDR_BITS   : natural := 15       -- 2^15 = 32768 >= 19200
  );
  port (
    -- Port A: AXI / MicroBlaze side
    clk_a  : in  std_logic;
    en_a   : in  std_logic;
    we_a   : in  std_logic_vector(3 downto 0);          -- one bit per byte (pixel)
    addr_a : in  unsigned(ADDR_BITS-1 downto 0);        -- word address = pixel index / 4
    din_a  : in  std_logic_vector(31 downto 0);
    dout_a : out std_logic_vector(31 downto 0);

    -- Port B: pixel / VGA side
    clk_b  : in  std_logic;
    en_b   : in  std_logic;
    addr_b : in  unsigned(ADDR_BITS-1 downto 0);
    dout_b : out std_logic_vector(31 downto 0)          -- caller picks the byte with pixel index mod 4
  );
end entity framebuffer_ram;

architecture rtl of framebuffer_ram is
begin
  -- TODO (Iko): dual-port RAM with byte-write enables on port A.
end architecture rtl;
