library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity spi_master is
  generic (HALF_PERIOD_CYCLES : integer := 125);
  port (
    clk, rst, start : in std_logic;
    tx_data : in std_logic_vector(7 downto 0);
    spi_miso : in std_logic;
    spi_sclk, spi_mosi, spi_cs_n : out std_logic;
    rx_data : out std_logic_vector(7 downto 0);
    busy, done : out std_logic
  );
end entity;

architecture rtl of spi_master is
  -- Ancho minimo de ceil(log2(D)); los invalidos se rechazan, no se recortan.
  function counter_width(d : integer) return positive is
    variable remaining : integer := d - 1;
    variable width : positive := 1;
  begin
    while remaining > 1 loop
      remaining := remaining / 2;
      width := width + 1;
    end loop;
    return width;
  end function;
  type state_type is (IDLE, TRANSFER, CS_HOLD);
  signal state : state_type;
  signal half_count : unsigned(counter_width(HALF_PERIOD_CYCLES)-1 downto 0);
  signal bit_index : unsigned(2 downto 0);
  signal tx_latched, rx_working : std_logic_vector(7 downto 0);
  signal start_prev, sclk_reg : std_logic;
begin
  assert HALF_PERIOD_CYCLES >= 2 and HALF_PERIOD_CYCLES <= 65535
    report "SPI_INVALID_DIVIDER: HALF_PERIOD_CYCLES must be 2..65535"
    severity failure;
  spi_sclk <= sclk_reg;

  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        state <= IDLE;
        half_count <= (others => '0');
        bit_index <= (others => '0');
        tx_latched <= (others => '0');
        rx_working <= (others => '0');
        rx_data <= (others => '0');
        start_prev <= '0';
        sclk_reg <= '0';
        spi_mosi <= '0';
        spi_cs_n <= '1';
        busy <= '0';
        done <= '0';
      else
        -- Historial incluso ocupado: descarta flancos sin encolarlos.
        start_prev <= start;
        done <= '0';
        case state is
          when IDLE =>
            if start = '1' and start_prev = '0' then
              -- n0: preparar el primer bit y contar D ciclos hasta la subida.
              tx_latched <= tx_data;
              rx_working <= (others => '0');
              bit_index <= to_unsigned(7, bit_index'length);
              half_count <= to_unsigned(HALF_PERIOD_CYCLES-1, half_count'length);
              spi_cs_n <= '0';
              spi_mosi <= tx_data(7);
              busy <= '1';
              state <= TRANSFER;
            end if;
          when TRANSFER =>
            if half_count = 0 then
              -- CE combinacional dentro del proceso; no agrega un ciclo.
              half_count <= to_unsigned(HALF_PERIOD_CYCLES-1, half_count'length);
              if sclk_reg = '0' then
                sclk_reg <= '1';
                -- Mode 0: muestrea el MISO preflanco al programar la subida.
                rx_working(to_integer(bit_index)) <= spi_miso;
              else
                sclk_reg <= '0';
                if bit_index = 0 then
                  -- n16D: conservar el ultimo MOSI durante el hold de CS.
                  state <= CS_HOLD;
                else
                  bit_index <= bit_index - 1;
                  spi_mosi <= tx_latched(to_integer(bit_index)-1);
                end if;
              end if;
            else
              half_count <= half_count - 1;
            end if;
          when CS_HOLD =>
            if half_count = 0 then
              -- n17D: RX working ya incluye el bit capturado en n15D.
              rx_data <= rx_working;
              spi_cs_n <= '1';
              spi_mosi <= '0';
              busy <= '0';
              done <= '1';
              state <= IDLE;
            else
              half_count <= half_count - 1;
            end if;
        end case;
      end if;
    end if;
  end process;
end architecture;
