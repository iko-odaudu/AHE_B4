-- vga_timing.vhd
-- Group B4, Retro Game Console. Owner: Iko. Testbench: Jaleel.
-- Status: PORTS ONLY (v1). The ports are fixed so the testbench can be written now.
--
-- Generates the 640x480 @ 60 Hz timing from a 25 MHz pixel clock.
-- Expected behaviour (see Register_Map_v1.md, section VGA timing):
--   hcount runs 0..799, vcount runs 0..524
--   hsync = '0' for hcount 656..751, otherwise '1' (active low)
--   vsync = '0' for vcount 490..491, otherwise '1' (active low)
--   active = '1' when hcount < 640 and vcount < 480
--   in_vblank = '1' when vcount >= 480
--   frame_start = '1' for exactly one clock when hcount = 0 and vcount = 0

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vga_timing is
  generic (
    H_VISIBLE : natural := 640;
    H_FRONT   : natural := 16;
    H_SYNC    : natural := 96;
    H_BACK    : natural := 48;
    V_VISIBLE : natural := 480;
    V_FRONT   : natural := 10;
    V_SYNC    : natural := 2;
    V_BACK    : natural := 33
  );
  port (
    clk_pix     : in  std_logic;                     -- 25 MHz pixel clock
    rst         : in  std_logic;                     -- synchronous reset, active high
    hcount      : out unsigned(9 downto 0);          -- current pixel in the line, 0..799
    vcount      : out unsigned(9 downto 0);          -- current line, 0..524
    hsync       : out std_logic;                     -- active low
    vsync       : out std_logic;                     -- active low
    active      : out std_logic;                     -- '1' inside the visible 640x480 area
    in_vblank   : out std_logic;                     -- '1' on lines 480..524
    frame_start : out std_logic                      -- one-clock pulse at (0,0)
  );
end entity vga_timing;

architecture rtl of vga_timing is

  -- total length of one line and one frame
  constant H_TOTAL : natural := H_VISIBLE + H_FRONT + H_SYNC + H_BACK;  -- 800
  constant V_TOTAL : natural := V_VISIBLE + V_FRONT + V_SYNC + V_BACK;  -- 525

  -- where the sync pulses start and end
  constant H_SYNC_START : natural := H_VISIBLE + H_FRONT;    -- 656
  constant H_SYNC_END   : natural := H_SYNC_START + H_SYNC;  -- 752
  constant V_SYNC_START : natural := V_VISIBLE + V_FRONT;    -- 490
  constant V_SYNC_END   : natural := V_SYNC_START + V_SYNC;  -- 492

  -- the two counters
  signal h_cnt : unsigned(9 downto 0) := (others => '0');  -- pixel in the line
  signal v_cnt : unsigned(9 downto 0) := (others => '0');  -- line in the frame

begin

  -- count pixels and lines
  process(clk_pix)
  begin
    if rising_edge(clk_pix) then
      if rst = '1' then
        h_cnt <= (others => '0');
        v_cnt <= (others => '0');
      else
        if h_cnt = H_TOTAL - 1 then          -- end of the line
          h_cnt <= (others => '0');
          if v_cnt = V_TOTAL - 1 then        -- end of the frame
            v_cnt <= (others => '0');
          else
            v_cnt <= v_cnt + 1;              -- next line
          end if;
        else
          h_cnt <= h_cnt + 1;                -- next pixel
        end if;
      end if;
    end if;
  end process;

  -- outputs
  hcount <= h_cnt;
  vcount <= v_cnt;

  hsync <= '0' when (h_cnt >= H_SYNC_START and h_cnt < H_SYNC_END) else '1';
  vsync <= '0' when (v_cnt >= V_SYNC_START and v_cnt < V_SYNC_END) else '1';

  active    <= '1' when (h_cnt < H_VISIBLE and v_cnt < V_VISIBLE) else '0';
  in_vblank <= '1' when (v_cnt >= V_VISIBLE) else '0';

  frame_start <= '1' when (h_cnt = 0 and v_cnt = 0 and rst = '0') else '0';

end architecture rtl;
