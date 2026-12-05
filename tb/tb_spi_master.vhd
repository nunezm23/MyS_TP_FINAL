library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_spi_master is
  generic (
    D : integer := 125;
    FULL_SUITE : boolean := true;
    WRONG_EXPECTED : boolean := false
  );
end entity;

architecture test of tb_spi_master is
  constant T : time := 8 ns;
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal start : std_logic := '0';
  signal tx_data, response, expected_tx, expected_rx : std_logic_vector(7 downto 0) := x"00";
  signal miso : std_logic := '0';
  signal sclk, mosi, cs_n, busy, done : std_logic;
  signal rx_data : std_logic_vector(7 downto 0);
  signal tco : time := 1 ns;
  signal idle_miso : std_logic := '0';
  signal finished : boolean := false;
  signal accepted, completed, aborted : natural := 0;
  signal scenario_count : natural := 0;
  signal bus_rises, bus_falls, bus_tx, bus_rx : natural := 0;

  function bit_value(b : std_logic) return natural is
  begin
    assert b = '0' or b = '1' report "BUS_UNKNOWN" severity failure;
    if b = '1' then return 1; else return 0; end if;
  end function;
begin
  clk <= not clk after T/2 when not finished else '0';
  dut : entity work.spi_master
    generic map (HALF_PERIOD_CYCLES => D)
    port map (clk, rst, start, tx_data, miso, sclk, mosi, cs_n, rx_data, busy, done);

  -- Driver exclusivo de estimulo MISO. No decodifica MOSI ni implementa Slave.
  -- Solo observa seleccion/bajadas; respuesta y retardo vienen del escenario.
  miso_driver : process(cs_n, sclk, rst, idle_miso)
    variable position : integer range 0 to 7 := 7;
  begin
    if rst = '1' or cs_n = '1' then
      miso <= idle_miso;
      position := 7;
    elsif cs_n'event and cs_n = '0' then
      position := 7;
      miso <= response(7) after tco;
    elsif sclk'event and sclk = '0' then
      if position > 0 then
        position := position - 1;
        miso <= response(position) after tco;
      end if;
    end if;
  end process;

  -- Conteo por eventos reales, complementario a las lecturas clk+1ps.
  -- Detecta tambien pulsos extra que no sobrevivan hasta la lectura sincrona.
  bus_monitor : process(cs_n, sclk, rst)
    variable selected : boolean := false;
    variable nr, nf, tx_byte, rx_byte : natural := 0;
    variable selected_at, last_edge : time := 0 ns;
  begin
    if rst = '1' then
      selected := false;
    else
      if cs_n'event and cs_n = '0' then
        assert not selected report "CS_RESELECTED" severity failure;
        selected := true;
        nr := 0; nf := 0; tx_byte := 0; rx_byte := 0;
        selected_at := now; last_edge := now;
      end if;
      if sclk'event then
        assert selected report "BUS_EDGE_OUTSIDE_FRAME" severity failure;
        assert now-last_edge = D*T report "BUS_HALF_PERIOD" severity failure;
        last_edge := now;
        if sclk = '1' then
          nr := nr + 1;
          assert nr <= 8 and nr = nf+1 report "BUS_RISING_COUNT" severity failure;
          tx_byte := 2*tx_byte + bit_value(mosi);
          rx_byte := 2*rx_byte + bit_value(miso);
        else
          nf := nf + 1;
          assert nf <= 8 and nf = nr report "BUS_FALLING_COUNT" severity failure;
        end if;
      end if;
      if cs_n'event and cs_n = '1' then
        assert selected and nr = 8 and nf = 8 report "BUS_CS_EDGE_COUNT" severity failure;
        assert now-selected_at = 17*D*T and now-last_edge = D*T
          report "BUS_CS_SETUP_HOLD" severity failure;
        assert tx_byte = to_integer(unsigned(expected_tx)) report "BUS_MOSI_BYTE" severity failure;
        assert rx_byte = to_integer(unsigned(response)) report "BUS_MISO_BYTE" severity failure;
        selected := false;
      end if;
      bus_rises <= nr; bus_falls <= nf; bus_tx <= tx_byte; bus_rx <= rx_byte;
    end if;
  end process;

  -- Comprobaciones subciclo: una lectura a clk+1ps no basta para ver glitches.
  timing_monitor : process(sclk, mosi, miso, cs_n, busy, done, rx_data)
    variable last_rise : time := 0 ns;
    variable had_rise : boolean := false;
  begin
    if rst = '0' then
      if sclk'event or mosi'event or cs_n'event or busy'event or done'event or rx_data'event then
        assert clk = '1' and clk'last_event = 0 ns
          report "OUTPUT_NOT_REGISTERED" severity failure;
      end if;
      if cs_n'event and cs_n = '0' then had_rise := false; end if;
      if sclk'event and sclk = '1' then
        assert cs_n = '0' report "SCLK_OUTSIDE_CS" severity failure;
        assert mosi'last_event >= 2 ns report "MOSI_SETUP" severity failure;
        assert miso'last_event >= 2 ns report "MISO_SETUP" severity failure;
        last_rise := now;
        had_rise := true;
      end if;
      if had_rise and (mosi'event or miso'event) then
        assert now-last_rise >= 2 ns report "DATA_HOLD" severity failure;
      end if;
    else
      had_rise := false;
    end if;
  end process;

  -- Oraculo por contrato publico: tiempo desde aceptacion, sin FSM/CE/indice DUT.
  -- Los bytes se acumulan aritmeticamente SOLO cuando el bus observado sube.
  monitor : process
    variable active : boolean := false;
    variable previous_start, previous_sclk, previous_mosi : std_logic := '0';
    variable age, rises, falls, observed_tx, observed_rx : natural := 0;
    variable held_rx : std_logic_vector(7 downto 0) := x"00";
    variable wanted_tx, wanted_rx : natural := 0;
    variable wanted_sclk, wanted_mosi : std_logic;
    variable slot : natural;
    variable first_rise, first_fall, last_rise, last_fall : natural := 0;
  begin
    wait until rising_edge(clk);
    -- Los controles estan estables desde la bajada. Guardar expectativas n0.
    wait for 1 ps;
    if rst = '1' then
      if active then aborted <= aborted + 1; end if;
      active := false;
      previous_start := '0';
      held_rx := x"00";
      assert cs_n = '1' and sclk = '0' and mosi = '0' and busy = '0' and done = '0' and rx_data = x"00"
        report "RESET_OUTPUTS" severity failure;
    else
      if active then
        age := age + 1;
        if age = 17*D then
          assert rises = 8 and falls = 8 report "EDGE_COUNT" severity failure;
          assert bus_rises = 8 and bus_falls = 8 and bus_tx = observed_tx and bus_rx = observed_rx
            report "EVENT_MONITOR_MISMATCH" severity failure;
          assert observed_tx = wanted_tx report "MOSI_BYTE_MISMATCH" severity failure;
          assert observed_rx = wanted_rx report "MISO_BYTE_MISMATCH" severity failure;
          assert to_integer(unsigned(rx_data)) = observed_rx report "RX_BUS_MISMATCH" severity failure;
          assert rx_data = expected_rx report "RX_EXPECTED_MISMATCH" severity failure;
          held_rx := expected_rx;
          assert cs_n = '1' and sclk = '0' and mosi = '0' and busy = '0' and done = '1'
            report "PUBLICATION_17D" severity failure;
          completed <= completed + 1;
          active := false;
          report "FRAME_PASS D=" & integer'image(D) & " TX=" & integer'image(observed_tx) &
            " RX=" & integer'image(observed_rx) & " rise1=" & integer'image(first_rise) &
            " fall1=" & integer'image(first_fall) & " rise8=" & integer'image(last_rise) &
            " fall8=" & integer'image(last_fall) & " done=" & integer'image(age) severity note;
        else
          assert cs_n = '0' and busy = '1' and done = '0' report "ACTIVE_CONTROL" severity failure;
          assert rx_data = held_rx report "EARLY_RX_PUBLICATION" severity failure;
          wanted_sclk := '0';
          if age < 16*D and (age/D) mod 2 = 1 then wanted_sclk := '1'; end if;
          assert sclk = wanted_sclk report "SCLK_CYCLE_SCHEDULE" severity failure;
          -- Solo el valor esperado usa el calendario; el byte observado usa eventos.
          slot := age/(2*D);
          if slot > 7 then slot := 7; end if;
          wanted_mosi := '0';
          if (wanted_tx/(2**(7-slot))) mod 2 = 1 then wanted_mosi := '1'; end if;
          assert mosi = wanted_mosi report "MOSI_SEQUENCE" severity failure;
          if mosi /= previous_mosi then
            assert previous_sclk = '1' and sclk = '0' report "MOSI_ORDERING" severity failure;
          end if;
        end if;
      elsif start = '1' and previous_start = '0' then
        active := true;
        age := 0;
        rises := 0; falls := 0; observed_tx := 0; observed_rx := 0;
        wanted_tx := to_integer(unsigned(expected_tx));
        wanted_rx := to_integer(unsigned(response));
        accepted <= accepted + 1;
        assert cs_n = '0' and sclk = '0' and mosi = expected_tx(7) and busy = '1' and done = '0'
          report "ACCEPTANCE_N0" severity failure;
        assert rx_data = held_rx report "RX_CHANGED_ON_START" severity failure;
      else
        assert cs_n = '1' and sclk = '0' and mosi = '0' and busy = '0' and done = '0'
          report "IDLE_OR_EXTRA_TRANSACTION" severity failure;
        assert rx_data = held_rx report "RX_CHANGED_IN_IDLE" severity failure;
      end if;
      if active and sclk /= previous_sclk then
        if sclk = '1' then
          rises := rises + 1;
          if rises = 1 then first_rise := age; end if;
          last_rise := age;
          assert rises <= 8 report "EXTRA_RISING_EDGE" severity failure;
          observed_tx := 2*observed_tx + bit_value(mosi);
          observed_rx := 2*observed_rx + bit_value(miso);
        else
          falls := falls + 1;
          if falls = 1 then first_fall := age; end if;
          last_fall := age;
          assert falls <= 8 report "EXTRA_FALLING_EDGE" severity failure;
        end if;
      end if;
      previous_start := start;
    end if;
    previous_sclk := sclk;
    previous_mosi := mosi;
  end process;

  stimulus : process
    variable expected_accepted, expected_completed, expected_aborted : natural := 0;
    variable scenarios : natural := 0;
    variable previous_accepted, previous_completed, previous_aborted : natural := 0;
    variable previous_expected_accepted, previous_expected_completed, previous_expected_aborted : natural := 0;
    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 2 ps; -- monitor clk+1ps y deltas de sus contadores ya asentados
    end procedure;
    procedure idle_cycles(count : positive) is
    begin
      for n in 1 to count loop tick; end loop;
    end procedure;
    procedure mark(id : string) is
    begin
      assert accepted = expected_accepted and completed = expected_completed and aborted = expected_aborted
        report "CASE_FRAME_ACCOUNTING" severity failure;
      report "CASE_COUNTS " & id & " D=" & integer'image(D) &
        " accepted_expected=" & integer'image(expected_accepted-previous_expected_accepted) &
        " accepted_actual=" & integer'image(accepted-previous_accepted) &
        " completed_expected=" & integer'image(expected_completed-previous_expected_completed) &
        " completed_actual=" & integer'image(completed-previous_completed) &
        " aborted_expected=" & integer'image(expected_aborted-previous_expected_aborted) &
        " aborted_actual=" & integer'image(aborted-previous_aborted) & " tco=" & time'image(tco) severity note;
      previous_accepted := accepted; previous_completed := completed; previous_aborted := aborted;
      previous_expected_accepted := expected_accepted;
      previous_expected_completed := expected_completed;
      previous_expected_aborted := expected_aborted;
      scenarios := scenarios + 1;
      scenario_count <= scenarios;
      report "CASE_PASS " & id & " D=" & integer'image(D) severity note;
    end procedure;
    procedure launch(tx, rx : natural) is
    begin
      wait until falling_edge(clk);
      rst <= '0'; start <= '1';
      tx_data <= std_logic_vector(to_unsigned(tx,8));
      expected_tx <= std_logic_vector(to_unsigned(tx,8));
      response <= std_logic_vector(to_unsigned(rx,8));
      expected_rx <= std_logic_vector(to_unsigned(rx,8));
      if WRONG_EXPECTED then expected_rx <= std_logic_vector(to_unsigned((rx+1) mod 256,8)); end if;
      tick;
      expected_accepted := expected_accepted + 1;
      assert accepted = expected_accepted report "ACCEPTED_COUNT" severity failure;
    end procedure;
    procedure finish_frame(mode : natural := 0) is
    begin
      for n in 1 to 17*D loop
        wait until falling_edge(clk);
        -- Cambiar TX en TODOS los ciclos ocupados, incluso ultima captura.
        tx_data <= std_logic_vector(to_unsigned(n mod 256,8));
        start <= '0';
        if mode = 1 then start <= '1'; end if; -- held
        if mode = 2 and n = D then start <= '1'; end if; -- pulso busy
        if mode = 3 and n >= 17*D then start <= '1'; end if; -- cierre
        if mode = 4 and n = 17*D-1 then start <= '1'; end if;
        tick;
      end loop;
      expected_completed := expected_completed + 1;
      assert completed = expected_completed report "COMPLETED_COUNT" severity failure;
    end procedure;
    procedure rearm is
    begin
      wait until falling_edge(clk); start <= '0'; tick;
    end procedure;
    procedure frame(tx, rx : natural) is
    begin
      launch(tx,rx); finish_frame; rearm;
    end procedure;
    procedure reset_at(nreset : positive) is
    begin
      launch(165,60);
      for n in 1 to nreset-1 loop
        wait until falling_edge(clk); start <= '0'; tick;
      end loop;
      wait until falling_edge(clk); rst <= '1'; start <= '1';
      wait for 1 ns;
      assert busy = '1' and cs_n = '0' report "RESET_NOT_SYNCHRONOUS" severity failure;
      tick;
      expected_aborted := expected_aborted + 1;
      assert aborted = expected_aborted and completed = expected_completed
        report "ABORT_COUNT" severity failure;
      -- Liberacion con start aun alto: historial reset obliga aceptar.
      launch(1,128); finish_frame; rearm;
      mark("U02_RESET_N" & integer'image(nreset));
    end procedure;
  begin
    idle_cycles(3);
    wait until falling_edge(clk); rst <= '0';
    idle_cycles(20); mark("U02_RESET_IDLE");
    frame(165,60); frame(90,195); mark("U01_TWO_FRAMES");
    if FULL_SUITE then
      frame(0,255); frame(255,0); frame(128,1); frame(1,128);
      frame(170,85); frame(85,170);
      for k in 0 to 7 loop
        frame(2**k,255-2**k);
        frame(255-2**k,2**k);
      end loop;
      mark("U03_BASE_WALKING_TX_CAPTURE");
      -- Minima separacion: cierre de A seguido por aceptacion de B en 17D+1.
      for k in 1 to 10 loop
        launch(165,60); finish_frame;
        launch(1,128); finish_frame; rearm;
      end loop;
      mark("U02_CONSECUTIVE_17D_PLUS_1");
      for pause in 0 to 2 loop
        if pause = 0 then idle_cycles(2);
        elsif pause = 1 then idle_cycles(10);
        else idle_cycles(100); end if;
        frame(128,1);
      end loop;
      mark("U02_IDLE_GAPS");
      for mode in 1 to 4 loop
        launch(165,60); finish_frame(mode);
        idle_cycles(17*D+20); -- held, busy, cierre, cierre-1: no transaccion extra
        rearm; frame(90,195);
        mark("U02_START_MODE" & integer'image(mode));
      end loop;
      reset_at(1); reset_at(D); reset_at(2*D);
      reset_at(15*D); reset_at(16*D); reset_at(17*D);
      -- Reset idle junto con start; al liberar, start alto acepta.
      wait until falling_edge(clk); rst <= '1'; start <= '1'; tick;
      launch(165,60); finish_frame; rearm; mark("U02_RESET_IDLE_START");
      for delay_case in 0 to 2 loop
        if delay_case = 0 then tco <= 1 ns;
        elsif delay_case = 1 then tco <= D*T/2;
        else tco <= D*T-2 ns; end if;
        frame(165,170); frame(90,85);
        mark("U03_MARGIN_" & integer'image(delay_case));
      end loop;
      for phase in 0 to 1 loop
        for n in 1 to 400 loop
          wait for 2 ns; idle_miso <= not idle_miso;
        end loop;
        if phase = 0 then frame(128,1); end if;
      end loop;
      mark("U03_MISO_IDLE");
    end if;
    rearm; idle_cycles(20);
    assert accepted = expected_accepted and completed = expected_completed and aborted = expected_aborted
      and accepted = completed + aborted report "FINAL_FRAME_ACCOUNTING" severity failure;
    report "COUNTS accepted=" & integer'image(accepted) & " completed=" & integer'image(completed) &
      " aborted=" & integer'image(aborted) & " scenarios=" & integer'image(scenarios) severity note;
    report "UNIT_PASS D=" & integer'image(D) severity note;
    finished <= true;
    wait;
  end process;

  watchdog : process
  begin
    wait for 2*100*(17*D+20)*T + 1 us;
    assert finished report "UNIT_WATCHDOG_TIMEOUT" severity failure;
    wait;
  end process;

  frame_watchdog : process
  begin
    wait until cs_n = '0';
    wait until cs_n = '1' for 2*(17*D+20)*T + 1 us;
    assert cs_n = '1' report "FRAME_WATCHDOG_TIMEOUT" severity failure;
  end process;
end architecture;
