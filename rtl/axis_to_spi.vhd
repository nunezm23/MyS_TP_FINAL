library ieee;
use ieee.std_logic_1164.all;

entity axis_to_spi is
  generic (HALF_PERIOD_CYCLES : integer := 100);
  port (
    s_axis_aclk, s_axis_aresetn : in std_logic;
    s_axis_tdata : in std_logic_vector(31 downto 0);
    s_axis_tvalid, s_axis_tlast : in std_logic;
    s_axis_tready : out std_logic;
    spi_sclk, spi_mosi, spi_cs_n : out std_logic;
    dbg_start, dbg_busy, dbg_done : out std_logic
  );
end entity;

architecture rtl of axis_to_spi is
  signal start_i, busy_i, done_i, spi_reset : std_logic;
  signal tx_data : std_logic_vector(7 downto 0);
begin
  -- El maestro CLP recibe reset síncrono activo alto.
  spi_reset <= not s_axis_aresetn;
  dbg_start <= start_i;
  dbg_busy <= busy_i;
  dbg_done <= done_i;

  adapter : entity work.axis_adapter
    port map (
      aclk => s_axis_aclk,
      aresetn => s_axis_aresetn,
      s_axis_tdata => s_axis_tdata,
      s_axis_tvalid => s_axis_tvalid,
      s_axis_tlast => s_axis_tlast,
      s_axis_tready => s_axis_tready,
      spi_busy => busy_i,
      spi_done => done_i,
      spi_tx_data => tx_data,
      spi_start => start_i
    );

  master : entity work.spi_master
    generic map (HALF_PERIOD_CYCLES => HALF_PERIOD_CYCLES)
    port map (
      clk => s_axis_aclk,
      rst => spi_reset,
      start => start_i,
      tx_data => tx_data,
      spi_miso => '0',
      spi_sclk => spi_sclk,
      spi_mosi => spi_mosi,
      spi_cs_n => spi_cs_n,
      rx_data => open,
      busy => busy_i,
      done => done_i
    );
end architecture;
