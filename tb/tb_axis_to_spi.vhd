library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_axis_to_spi is
end entity;

architecture test of tb_axis_to_spi is
  constant PERIOD : time := 10 ns;
  constant DIVIDER : positive := 100;
  type byte_list is array (natural range <>) of std_logic_vector(7 downto 0);
  constant PATTERN : byte_list := (x"A5", x"3C", x"42", x"96", x"00", x"FF");
  signal clk : std_logic := '0';
  signal reset_n : std_logic := '0';
  signal tdata : std_logic_vector(31 downto 0) := (others => '0');
  signal tvalid, tlast : std_logic := '0';
  signal tready : std_logic;
  signal sclk, mosi, cs_n, start, busy, done : std_logic;
  signal accepted, started, completed, aborted, stalled : natural := 0;
  signal finished : boolean := false;
begin
  clk <= not clk after PERIOD / 2 when not finished else '0';

  dut : entity work.axis_to_spi
    generic map (HALF_PERIOD_CYCLES => DIVIDER)
    port map (
      s_axis_aclk => clk, s_axis_aresetn => reset_n,
      s_axis_tdata => tdata, s_axis_tvalid => tvalid,
      s_axis_tlast => tlast, s_axis_tready => tready,
      spi_sclk => sclk, spi_mosi => mosi, spi_cs_n => cs_n,
      dbg_start => start, dbg_busy => busy, dbg_done => done
    );

  -- El marcador de referencia proviene de los handshakes y de los flancos del bus.
  monitor : process
    variable cycle : natural := 0;
    variable accepted_at, selected_at, last_edge : natural := 0;
    variable rises, falls : natural := 0;
    variable pending, launched, held : boolean := false;
    variable previous_cs : std_logic := '1';
    variable previous_sclk, previous_mosi, held_last : std_logic := '0';
    variable held_data : std_logic_vector(31 downto 0);
    variable expected_byte, observed_byte : std_logic_vector(7 downto 0);
  begin
    wait until rising_edge(clk);
    cycle := cycle + 1;
    if reset_n = '0' then
      assert tready = '0' and start = '0' report "INTEGRATION_RESET_HANDSHAKE" severity failure;
      if pending then
        assert launched and previous_cs = '0' and rises = 1
          report "INTEGRATION_RESET_DID_NOT_INTERRUPT_FRAME" severity failure;
        aborted <= aborted + 1;
      end if;
      pending := false;
      launched := false;
      held := false;

      wait for 1 ps;
      assert cs_n = '1' and sclk = '0' and mosi = '0' and busy = '0' and done = '0'
        report "INTEGRATION_RESET_SPI" severity failure;
    else
      if held then
        assert tvalid = '1' and tdata = held_data and tlast = held_last
          report "INTEGRATION_SOURCE_NOT_STABLE" severity failure;
      end if;
      held := tvalid = '1' and tready = '0';
      if held then
        held_data := tdata;
        held_last := tlast;
        stalled <= stalled + 1;
      end if;

      if tvalid = '1' and tready = '1' then
        assert not pending and busy = '0' and cs_n = '1'
          report "INTEGRATION_OVERLAPPING_HANDSHAKE" severity failure;
        assert tdata(31 downto 8) = x"000000" report "INTEGRATION_SOURCE_RESERVED_LANES" severity failure;
        expected_byte := tdata(7 downto 0);
        accepted_at := cycle;
        pending := true;
        accepted <= accepted + 1;
      end if;

      if start = '1' then
        assert pending and not launched and cycle = accepted_at + 1
          report "INTEGRATION_START_TIMING_OR_DUPLICATE" severity failure;
        launched := true;
        started <= started + 1;
      end if;

      wait for 1 ps;
      if cs_n = '0' then
        assert pending and launched and busy = '1' and done = '0' and tready = '0'
          report "INTEGRATION_SPI_ACTIVE_CONTROL" severity failure;
        if previous_cs = '1' then
          assert cycle = accepted_at + 1 and sclk = '0' and mosi = expected_byte(7)
            report "INTEGRATION_SPI_SELECTION" severity failure;
          selected_at := cycle;
          last_edge := cycle;
          rises := 0;
          falls := 0;
          observed_byte := (others => '0');
        elsif sclk /= previous_sclk then
          assert cycle - last_edge = DIVIDER report "INTEGRATION_SPI_HALF_PERIOD" severity failure;
          last_edge := cycle;
          if sclk = '1' then
            rises := rises + 1;
            assert rises <= 8 and rises = falls + 1 and mosi = previous_mosi
              report "INTEGRATION_SPI_SAMPLING_EDGE" severity failure;
            observed_byte := observed_byte(6 downto 0) & mosi;
          else
            falls := falls + 1;
            assert falls <= 8 and falls = rises report "INTEGRATION_SPI_FALLING_EDGE" severity failure;
          end if;
        else
          assert mosi = previous_mosi report "INTEGRATION_MOSI_NOT_STABLE" severity failure;
        end if;
      elsif previous_cs = '0' then
        assert pending and launched and rises = 8 and falls = 8
          report "INTEGRATION_SPI_EDGE_COUNT_OR_EXTRA_FRAME" severity failure;
        assert cycle - last_edge = DIVIDER and cycle - selected_at = 17 * DIVIDER
          report "INTEGRATION_SPI_CS_HOLD_OR_DURATION" severity failure;
        assert observed_byte = expected_byte report "INTEGRATION_SPI_BYTE_OR_ORDER" severity failure;
        assert sclk = '0' and busy = '0' and done = '1' and tready = '0'
          report "INTEGRATION_SPI_COMPLETION_CONTROL" severity failure;
        pending := false;
        launched := false;
        completed <= completed + 1;
        report "SPI_FRAME byte=" & integer'image(to_integer(unsigned(observed_byte))) &
               " edges=8 cs_cycles=" & integer'image(cycle - selected_at) severity note;
      else
        assert sclk = '0' and mosi = '0' and busy = '0' and done = '0'
          report "INTEGRATION_SPI_IDLE_OR_EXTRA_DONE" severity failure;
      end if;
    end if;
    previous_cs := cs_n;
    previous_sclk := sclk;
    previous_mosi := mosi;
  end process;

  estimulo : process
    procedure enviar(byte_value : std_logic_vector(7 downto 0); last : std_logic) is
    begin
      wait until falling_edge(clk);
      tvalid <= '1';
      tdata <= x"000000" & byte_value;
      tlast <= last;
      wait until rising_edge(clk) and tready = '1';
    end procedure;
  begin
    wait for 2 * PERIOD;
    wait until falling_edge(clk);
    reset_n <= '1';

    -- Cuatro palabras de un paquete y dos de otro, sin burbujas de TVALID.
    for i in PATTERN'range loop
      if i = 3 or i = PATTERN'high then
        enviar(PATTERN(i), '1');
      else
        enviar(PATTERN(i), '0');
      end if;
    end loop;
    wait until falling_edge(clk);
    tvalid <= '0';
    wait until completed = PATTERN'length;

    -- Abortar un byte luego de su primera subida SCLK.
    enviar(x"69", '1');
    wait until falling_edge(clk);
    tvalid <= '0';
    wait until rising_edge(sclk);
    wait until falling_edge(clk);
    reset_n <= '0';
    wait for 2 * PERIOD;
    reset_n <= '1';

    enviar(x"96", '1');
    wait until falling_edge(clk);
    tvalid <= '0';
    wait until completed = PATTERN'length + 1;

    -- Dejar pasar la duración de otra trama para detectar repeticiones.
    wait for 18 * DIVIDER * PERIOD;
    assert accepted = 8 and started = 8 and completed = 7 and aborted = 1 and stalled > 0
      report "INTEGRATION_FINAL_ACCOUNTING" severity failure;
    assert accepted = completed + aborted
      report "INTEGRATION_FRAME_PER_HANDSHAKE" severity failure;
    report "INTEGRATION_PASS accepted=8 started=8 completed=7 aborted=1 stalled=" &
           integer'image(stalled) severity note;
    finished <= true;
    wait;
  end process;

  watchdog : process
  begin
    wait for 200 us;
    assert finished report "INTEGRATION_WATCHDOG_TIMEOUT" severity failure;
    wait;
  end process;
end architecture;
