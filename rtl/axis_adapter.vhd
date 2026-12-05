library ieee;
use ieee.std_logic_1164.all;

entity axis_adapter is
  port (
    aclk, aresetn : in std_logic;
    s_axis_tdata : in std_logic_vector(31 downto 0);
    s_axis_tvalid, s_axis_tlast : in std_logic;
    s_axis_tready : out std_logic;
    spi_busy, spi_done : in std_logic;
    spi_tx_data : out std_logic_vector(7 downto 0);
    spi_start : out std_logic
  );
end entity;

architecture rtl of axis_adapter is
  type state_type is (IDLE, START_SPI, WAIT_SPI);
  signal state : state_type;
  signal ready_i : std_logic;
  signal payload : std_logic_vector(7 downto 0);
begin
  ready_i <= '1' when aresetn = '1' and state = IDLE and spi_busy = '0' else '0';
  s_axis_tready <= ready_i;
  spi_start <= '1' when aresetn = '1' and state = START_SPI else '0';
  spi_tx_data <= payload;

  process (aclk)
  begin
    if rising_edge(aclk) then
      if aresetn = '0' then
        state <= IDLE;
        payload <= (others => '0');
      else
        case state is
          when IDLE =>
            if s_axis_tvalid = '1' and ready_i = '1' then
              -- Cada palabra aceptada produce su propia trama. TLAST marca el lote.
              payload <= s_axis_tdata(7 downto 0);
              state <= START_SPI;
            end if;
          when START_SPI =>
            state <= WAIT_SPI;
          when WAIT_SPI =>
            if spi_done = '1' then
              state <= IDLE;
            end if;
        end case;
      end if;
    end if;
  end process;
end architecture;
