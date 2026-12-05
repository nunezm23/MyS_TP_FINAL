library ieee;
use ieee.std_logic_1164.all;

entity tb_axis_adapter is
end entity;

architecture test of tb_axis_adapter is
  constant PERIOD : time := 10 ns;
  signal clk : std_logic := '0';
  signal reset_n : std_logic := '0';
  signal tdata : std_logic_vector(31 downto 0) := (others => '0');
  signal tvalid, tlast : std_logic := '0';
  signal tready : std_logic;
  signal busy, done : std_logic := '0';
  signal start : std_logic;
  signal tx_data : std_logic_vector(7 downto 0);
  signal accepted, started : natural := 0;
  signal finished : boolean := false;
begin
  clk <= not clk after PERIOD / 2 when not finished else '0';

  dut : entity work.axis_adapter
    port map (
      aclk => clk, aresetn => reset_n,
      s_axis_tdata => tdata, s_axis_tvalid => tvalid,
      s_axis_tlast => tlast, s_axis_tready => tready,
      spi_busy => busy, spi_done => done,
      spi_tx_data => tx_data, spi_start => start
    );

  contar : process(clk)
  begin
    if rising_edge(clk) then
      if reset_n = '0' then
        assert tready = '0' and start = '0' report "ADAPTER_RESET_OUTPUTS" severity failure;
      else
        if tvalid = '1' and tready = '1' then
          accepted <= accepted + 1;
        end if;
        if start = '1' then
          started <= started + 1;
        end if;
      end if;
    end if;
  end process;

  estimulo : process
    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ps;
    end procedure;
  begin
    tick;
    assert tx_data = x"00" report "ADAPTER_RESET_DATA" severity failure;

    wait until falling_edge(clk);
    reset_n <= '1';
    tick;
    assert tready = '1' and start = '0' and tx_data = x"00"
      report "ADAPTER_READY_WITHOUT_VALID" severity failure;

    -- El emisor mantiene el beat hasta el flanco con READY.
    wait until falling_edge(clk);
    tvalid <= '1';
    tlast <= '0';
    tdata <= x"DECADE96";
    busy <= '1';
    tick;
    assert tready = '0' and accepted = 0 and start = '0' and tx_data = x"00"
      report "ADAPTER_IDLE_BUSY_BACKPRESSURE" severity failure;

    wait until falling_edge(clk);
    busy <= '0';
    tick;
    assert accepted = 1 and started = 0 and tx_data = x"96" and start = '1' and tready = '0'
      report "ADAPTER_FIRST_CAPTURE_START" severity failure;

    -- El siguiente beat llega en cuanto el emisor completa el anterior.
    wait until falling_edge(clk);
    tdata <= x"00000042";
    tlast <= '1';
    tick;
    assert accepted = 1 and started = 1 and tx_data = x"96" and start = '0' and tready = '0'
      report "ADAPTER_START_WIDTH_OR_DATA" severity failure;

    for cycle in 1 to 4 loop
      wait until falling_edge(clk);
      busy <= '1';
      tick;
      assert accepted = 1 and started = 1 and tx_data = x"96" and start = '0' and tready = '0'
        report "ADAPTER_BUSY_HOLD" severity failure;
    end loop;

    -- La bajada de BUSY no sustituye al pulso DONE.
    wait until falling_edge(clk);
    busy <= '0';
    tick;
    assert accepted = 1 and tx_data = x"96" and start = '0' and tready = '0'
      report "ADAPTER_WAIT_FOR_DONE" severity failure;
    wait until falling_edge(clk);
    done <= '1';
    tick;
    assert accepted = 1 and tx_data = x"96" and start = '0' and tready = '1'
      report "ADAPTER_RETURN_TO_IDLE" severity failure;

    wait until falling_edge(clk);
    done <= '0';
    tick;
    assert accepted = 2 and started = 1 and tx_data = x"42" and start = '1' and tready = '0'
      report "ADAPTER_PENDING_CAPTURE" severity failure;

    wait until falling_edge(clk);
    tvalid <= '0';
    tick;
    assert started = 2 and tx_data = x"42" and start = '0' and tready = '0'
      report "ADAPTER_SECOND_START" severity failure;

    -- Reset en WAIT_SPI. Al liberar, no debe aparecer un START pendiente.
    wait until falling_edge(clk);
    reset_n <= '0';
    tick;
    assert tready = '0' and start = '0' and tx_data = x"00"
      report "ADAPTER_RESET_DURING_WAIT" severity failure;
    wait until falling_edge(clk);
    reset_n <= '1';
    tick;
    assert tready = '1' and start = '0' and accepted = 2 and started = 2
      report "ADAPTER_IDLE_AFTER_RESET" severity failure;

    wait until falling_edge(clk);
    tdata <= x"000000A5";
    tvalid <= '1';
    tlast <= '0';
    tick;
    assert accepted = 3 and tx_data = x"A5" and start = '1'
      report "ADAPTER_CAPTURE_AFTER_RESET" severity failure;
    wait until falling_edge(clk);
    tvalid <= '0';
    tick;
    assert started = 3 and start = '0' and tready = '0'
      report "ADAPTER_START_AFTER_RESET" severity failure;

    wait until falling_edge(clk);
    done <= '1';
    tick;
    assert tready = '1' and start = '0' and accepted = started
      report "ADAPTER_FINAL_ACCOUNTING" severity failure;
    report "ADAPTER_PASS accepted=3 started=3" severity note;
    finished <= true;
    wait;
  end process;

  watchdog : process
  begin
    wait for 2 us;
    assert finished report "ADAPTER_WATCHDOG_TIMEOUT" severity failure;
    wait;
  end process;
end architecture;
