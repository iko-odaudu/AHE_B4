-- display_ip_top.vhd
-- Group B4, Retro Game Console. Owner: Iko. v1 (written with AI help, would be declared in the report).
-- Our display IP: AXI4-Lite registers + frame buffer + VGA timing + 2x scaling + test pattern.
-- Two clocks: AXI side 100 MHz, pixel side 25 MHz. Pixels cross through the dual-port RAM,
-- reset/CTRL/SCROLL_Y and vblank cross through 2-flop synchronisers.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display_ip_top is
  generic (
    C_S_AXI_DATA_WIDTH : integer := 32;
    C_S_AXI_ADDR_WIDTH : integer := 18      -- 256 KB window
  );
  port (
    -- Pixel clock from the Clocking Wizard
    pixel_clk     : in  std_logic;          -- 25 MHz

    -- VGA connector (Nexys A7)
    vga_hs        : out std_logic;
    vga_vs        : out std_logic;
    vga_r         : out std_logic_vector(3 downto 0);
    vga_g         : out std_logic_vector(3 downto 0);
    vga_b         : out std_logic_vector(3 downto 0);

    -- interrupt, not used in v1 (we poll STATUS)
    irq_vblank    : out std_logic;

    -- AXI4-Lite slave (100 MHz)
    s_axi_aclk    : in  std_logic;
    s_axi_aresetn : in  std_logic;
    s_axi_awaddr  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
    s_axi_awprot  : in  std_logic_vector(2 downto 0);
    s_axi_awvalid : in  std_logic;
    s_axi_awready : out std_logic;
    s_axi_wdata   : in  std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
    s_axi_wstrb   : in  std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
    s_axi_wvalid  : in  std_logic;
    s_axi_wready  : out std_logic;
    s_axi_bresp   : out std_logic_vector(1 downto 0);
    s_axi_bvalid  : out std_logic;
    s_axi_bready  : in  std_logic;
    s_axi_araddr  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
    s_axi_arprot  : in  std_logic_vector(2 downto 0);
    s_axi_arvalid : in  std_logic;
    s_axi_arready : out std_logic;
    s_axi_rdata   : out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
    s_axi_rresp   : out std_logic_vector(1 downto 0);
    s_axi_rvalid  : out std_logic;
    s_axi_rready  : in  std_logic
  );
end entity display_ip_top;

architecture rtl of display_ip_top is

  constant VERSION_VALUE : std_logic_vector(31 downto 0) := x"B4C00001";
  constant FB_HEIGHT     : natural := 240;   -- frame buffer height in lines

  -- register numbers (offset / 4)
  constant REG_CTRL        : natural := 0;   -- 0x00
  constant REG_STATUS      : natural := 1;   -- 0x04
  constant REG_VERSION     : natural := 2;   -- 0x08
  constant REG_SCROLL_Y    : natural := 3;   -- 0x0C
  constant REG_TRANSPARENT : natural := 4;   -- 0x10

  -- AXI side (100 MHz)
  signal awready_r : std_logic := '0';
  signal wready_r  : std_logic := '0';
  signal bvalid_r  : std_logic := '0';
  signal arready_r : std_logic := '0';
  signal rvalid_r  : std_logic := '0';
  signal rdata_r   : std_logic_vector(31 downto 0) := (others => '0');

  signal wr_en      : std_logic;
  signal rd_start   : std_logic;
  signal rd_pending : std_logic := '0';
  signal rd_addr    : std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0) := (others => '0');
  signal ctrl_reg        : std_logic_vector(31 downto 0) := x"00000002";  -- test pattern on
  signal scroll_reg      : std_logic_vector(31 downto 0) := (others => '0');
  signal transparent_reg : std_logic_vector(31 downto 0) := x"000000E3";
  signal frame_count     : unsigned(15 downto 0) := (others => '0');
  signal fb_en_a   : std_logic;
  signal fb_we_a   : std_logic_vector(3 downto 0);
  signal fb_addr_a : unsigned(14 downto 0);
  signal fb_dout_a : std_logic_vector(31 downto 0);
  signal vblank_meta, vblank_sync, vblank_last : std_logic := '0';

  -- pixel side (25 MHz)
  signal rst_meta, rst_px : std_logic := '1';
  signal ctrl_meta, ctrl_px     : std_logic_vector(2 downto 0) := "010";
  signal scroll_meta, scroll_s2 : std_logic_vector(7 downto 0) := (others => '0');
  signal scroll_px              : unsigned(7 downto 0) := (others => '0');
  signal hcount, vcount : unsigned(9 downto 0);
  signal hsync, vsync, active, in_vblank, frame_start : std_logic;
  signal y_sum, y_fb : unsigned(9 downto 0);
  signal fb_addr_b : unsigned(14 downto 0);
  signal fb_dout_b : std_logic_vector(31 downto 0);
  signal hs_d1, vs_d1, active_d1 : std_logic := '1';
  signal hcount_d1, vcount_d1    : unsigned(9 downto 0) := (others => '0');
  signal byte_sel_d1             : unsigned(1 downto 0) := (others => '0');
  signal fb_pixel, tp_pixel, out_pixel : std_logic_vector(7 downto 0);

  -- keep the synchroniser flip-flops together
  attribute ASYNC_REG : string;
  attribute ASYNC_REG of rst_meta, rst_px       : signal is "TRUE";
  attribute ASYNC_REG of ctrl_meta, ctrl_px     : signal is "TRUE";
  attribute ASYNC_REG of scroll_meta, scroll_s2 : signal is "TRUE";
  attribute ASYNC_REG of vblank_meta, vblank_sync : signal is "TRUE";

begin

  -- PART 1: AXI4-Lite slave (100 MHz)
  -- writes win over reads, so both never use the RAM port in the same clock
  wr_en    <= awready_r and s_axi_awvalid and wready_r and s_axi_wvalid;
  rd_start <= arready_r and s_axi_arvalid;

  axi_write : process(s_axi_aclk)
    variable reg_no : natural range 0 to 1023;
  begin
    if rising_edge(s_axi_aclk) then
      if s_axi_aresetn = '0' then
        awready_r       <= '0';
        wready_r        <= '0';
        bvalid_r        <= '0';
        ctrl_reg        <= x"00000002";
        scroll_reg      <= (others => '0');
        transparent_reg <= x"000000E3";
      else
        -- accept address and data together
        if awready_r = '0' and arready_r = '0' and bvalid_r = '0'
           and s_axi_awvalid = '1' and s_axi_wvalid = '1' then
          awready_r <= '1';
          wready_r  <= '1';
        else
          awready_r <= '0';
          wready_r  <= '0';
        end if;

        -- register writes (frame buffer writes go straight to the RAM)
        if wr_en = '1' and s_axi_awaddr(17 downto 12) = "000000" then
          reg_no := to_integer(unsigned(s_axi_awaddr(11 downto 2)));
          for b in 0 to 3 loop
            if s_axi_wstrb(b) = '1' then
              case reg_no is
                when REG_CTRL        => ctrl_reg(8*b+7 downto 8*b)        <= s_axi_wdata(8*b+7 downto 8*b);
                when REG_SCROLL_Y    => scroll_reg(8*b+7 downto 8*b)      <= s_axi_wdata(8*b+7 downto 8*b);
                when REG_TRANSPARENT => transparent_reg(8*b+7 downto 8*b) <= s_axi_wdata(8*b+7 downto 8*b);
                when others          => null;
              end case;
            end if;
          end loop;
        end if;

        if wr_en = '1' then
          bvalid_r <= '1';
        elsif s_axi_bready = '1' then
          bvalid_r <= '0';
        end if;
      end if;
    end if;
  end process;

  -- read: accept the address, wait 1 clock for the RAM, then send the data
  axi_read : process(s_axi_aclk)
    variable reg_no : natural range 0 to 1023;
  begin
    if rising_edge(s_axi_aclk) then
      if s_axi_aresetn = '0' then
        arready_r  <= '0';
        rvalid_r   <= '0';
        rd_pending <= '0';
        rdata_r    <= (others => '0');
      else
        if arready_r = '0' and rd_pending = '0' and rvalid_r = '0' and awready_r = '0'
           and s_axi_arvalid = '1' and not (s_axi_awvalid = '1' and s_axi_wvalid = '1') then
          arready_r <= '1';
        else
          arready_r <= '0';
        end if;

        if rd_start = '1' then
          rd_addr    <= s_axi_araddr;
          rd_pending <= '1';
        end if;

        if rd_pending = '1' then
          rd_pending <= '0';
          rvalid_r   <= '1';
          if rd_addr(17) = '1' then
            rdata_r <= fb_dout_a;
          elsif rd_addr(16 downto 12) /= "00000" then
            rdata_r <= (others => '0');      -- sprite area, later
          else
            reg_no := to_integer(unsigned(rd_addr(11 downto 2)));
            case reg_no is
              when REG_CTRL        => rdata_r <= ctrl_reg;
              when REG_STATUS      => rdata_r <= std_logic_vector(frame_count) & x"000" & "000" & vblank_sync;
              when REG_VERSION     => rdata_r <= VERSION_VALUE;
              when REG_SCROLL_Y    => rdata_r <= scroll_reg;
              when REG_TRANSPARENT => rdata_r <= transparent_reg;
              when others          => rdata_r <= (others => '0');
            end case;
          end if;
        elsif rvalid_r = '1' and s_axi_rready = '1' then
          rvalid_r <= '0';
        end if;
      end if;
    end if;
  end process;

  s_axi_awready <= awready_r;
  s_axi_wready  <= wready_r;
  s_axi_bvalid  <= bvalid_r;
  s_axi_bresp   <= "00";
  s_axi_arready <= arready_r;
  s_axi_rvalid  <= rvalid_r;
  s_axi_rdata   <= rdata_r;
  s_axi_rresp   <= "00";

  -- vblank into the AXI side, count frames when vblank ends (= new frame starts)
  status_sync : process(s_axi_aclk)
  begin
    if rising_edge(s_axi_aclk) then
      vblank_meta <= in_vblank;
      vblank_sync <= vblank_meta;
      vblank_last <= vblank_sync;
      if s_axi_aresetn = '0' then
        frame_count <= (others => '0');
      elsif vblank_last = '1' and vblank_sync = '0' then
        frame_count <= frame_count + 1;
      end if;
    end if;
  end process;

  -- PART 2: frame buffer (port A = AXI at 0x20000 and up, port B = pixels)
  fb_en_a   <= wr_en or rd_start;
  fb_we_a   <= s_axi_wstrb when (wr_en = '1' and s_axi_awaddr(17) = '1') else "0000";
  fb_addr_a <= unsigned(s_axi_awaddr(16 downto 2)) when wr_en = '1'
               else unsigned(s_axi_araddr(16 downto 2));

  fb : entity work.framebuffer_ram
    port map (
      clk_a  => s_axi_aclk,
      en_a   => fb_en_a,
      we_a   => fb_we_a,
      addr_a => fb_addr_a,
      din_a  => s_axi_wdata,
      dout_a => fb_dout_a,
      clk_b  => pixel_clk,
      en_b   => active,
      addr_b => fb_addr_b,
      dout_b => fb_dout_b
    );

  -- PART 3: pixel side (25 MHz)
  px_sync : process(pixel_clk)
  begin
    if rising_edge(pixel_clk) then
      rst_meta    <= not s_axi_aresetn;
      rst_px      <= rst_meta;
      ctrl_meta   <= ctrl_reg(2 downto 0);
      ctrl_px     <= ctrl_meta;
      scroll_meta <= scroll_reg(7 downto 0);
      scroll_s2   <= scroll_meta;
      -- scroll only changes during vblank, so the picture never jumps mid-screen
      if rst_px = '1' then
        scroll_px <= (others => '0');
      elsif in_vblank = '1' then
        if unsigned(scroll_s2) < FB_HEIGHT then
          scroll_px <= unsigned(scroll_s2);
        else
          scroll_px <= (others => '0');   -- 240 and up not allowed
        end if;
      end if;
    end if;
  end process;

  timing : entity work.vga_timing
    port map (
      clk_pix     => pixel_clk,
      rst         => rst_px,
      hcount      => hcount,
      vcount      => vcount,
      hsync       => hsync,
      vsync       => vsync,
      active      => active,
      in_vblank   => in_vblank,
      frame_start => frame_start
    );

  -- 2x2 scaling: screen (h, v) shows frame buffer (h/2, v/2 + scroll), wrapped at 240
  y_sum <= resize(vcount(9 downto 1), 10) + scroll_px;
  y_fb  <= y_sum - FB_HEIGHT when y_sum >= FB_HEIGHT else y_sum;

  -- word address = y*80 + x/4, and y*80 = y*64 + y*16 (shifts and adds)
  fb_addr_b <= shift_left(resize(y_fb, 15), 6) + shift_left(resize(y_fb, 15), 4)
               + resize(hcount(9 downto 3), 15);

  -- stage 1: delay by 1 clock to line up with the RAM output
  stage1 : process(pixel_clk)
  begin
    if rising_edge(pixel_clk) then
      hs_d1       <= hsync;
      vs_d1       <= vsync;
      active_d1   <= active;
      hcount_d1   <= hcount;
      vcount_d1   <= vcount;
      byte_sel_d1 <= hcount(2 downto 1);    -- which pixel of the 4 in the word
    end if;
  end process;

  with byte_sel_d1 select
    fb_pixel <= fb_dout_b(7 downto 0)   when "00",
                fb_dout_b(15 downto 8)  when "01",
                fb_dout_b(23 downto 16) when "10",
                fb_dout_b(31 downto 24) when others;

  -- test pattern: white border, then 10 colour bars of 64 pixels
  test_pattern : process(hcount_d1, vcount_d1)
  begin
    if hcount_d1 = 0 or hcount_d1 = 639 or vcount_d1 = 0 or vcount_d1 = 479 then
      tp_pixel <= x"FF";
    else
      case to_integer(hcount_d1(9 downto 6)) is
        when 0      => tp_pixel <= x"FF";  -- white
        when 1      => tp_pixel <= x"FC";  -- yellow
        when 2      => tp_pixel <= x"1F";  -- cyan
        when 3      => tp_pixel <= x"1C";  -- green
        when 4      => tp_pixel <= x"E3";  -- magenta
        when 5      => tp_pixel <= x"E0";  -- red
        when 6      => tp_pixel <= x"03";  -- blue
        when 7      => tp_pixel <= x"92";  -- grey
        when 8      => tp_pixel <= x"F0";  -- orange
        when others => tp_pixel <= x"00";  -- black
      end case;
    end if;
  end process;

  -- TEST_PATTERN wins, then DISPLAY_EN, otherwise black
  out_pixel <= x"00"     when active_d1 = '0' else
               tp_pixel  when ctrl_px(1) = '1' else
               fb_pixel  when ctrl_px(0) = '1' else
               x"00";

  -- stage 2: output registers, RGB332 to 4 bits per colour
  stage2 : process(pixel_clk)
  begin
    if rising_edge(pixel_clk) then
      vga_hs <= hs_d1;
      vga_vs <= vs_d1;
      vga_r  <= out_pixel(7 downto 5) & out_pixel(7);
      vga_g  <= out_pixel(4 downto 2) & out_pixel(4);
      vga_b  <= out_pixel(1 downto 0) & out_pixel(1 downto 0);
    end if;
  end process;

  irq_vblank <= '0';

end architecture rtl;
