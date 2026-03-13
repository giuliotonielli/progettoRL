-- TB EXAMPLE PFRL 2025-2026 + TEST RESET ASINCRONO

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity project_tb is
end project_tb;

architecture project_tb_arch of project_tb is
    constant CLOCK_PERIOD : time := 20 ns;
    signal tb_clk : std_logic := '0';
    signal tb_rst, tb_start, tb_done : std_logic;
    signal  tb_o_task_id : std_logic_vector(5 downto 0);
    signal  tb_task_priority, tb_op : std_logic_vector(1 downto 0);
    signal tb_i_task_id : std_logic_vector(5 downto 0);

    signal tb_o_mem_addr, exc_o_mem_addr, init_o_mem_addr : std_logic_vector(15 downto 0);
    signal tb_o_mem_data, exc_o_mem_data, init_o_mem_data : std_logic_vector(7 downto 0);
    signal tb_i_mem_data : std_logic_vector(7 downto 0);
    signal tb_o_mem_we, tb_o_mem_en, exc_o_mem_we, exc_o_mem_en, init_o_mem_we, init_o_mem_en : std_logic;

    type ram_type is array (65535 downto 0) of std_logic_vector(7 downto 0);
    signal RAM : ram_type := (OTHERS => "00000000");

    -- Aggiunto: campi per i test di reset asincrono.
    -- Per gli scenari normali is_reset_test=false e i campi rst_* / rec_* sono ignorati.
    -- rst_after_clks:
    --   0     = rst in IDLE (nessuna op avviata)
    --   1..14 = avvia la pre-rst op, aspetta N fronti di salita, poi rst
    --   15    = avvia la pre-rst op, aspetta rising_edge(tb_done), poi rst in DONE
    --   16    = glitch: 3 impulsi rapidi di rst in IDLE
    type scenario_config_type_t is record
        task_id          : std_logic_vector(5 downto 0);
        task_priority    : std_logic_vector(1 downto 0);
        op               : std_logic_vector(1 downto 0);
        is_reset_test    : boolean;
        rst_after_clks   : integer range 0 to 16;
        rec_task_id      : std_logic_vector(5 downto 0);
        rec_priority     : std_logic_vector(1 downto 0);
        rec_op           : std_logic_vector(1 downto 0);
    end record scenario_config_type_t;

    -- Aggiornato: 9 scenari base + 1 setup + 6 test reset = 16 scenari totali
    constant SCENARIO_SIZE : integer := 16;
    type scenario_config_type is array (0 to SCENARIO_SIZE-1) of scenario_config_type_t;

    signal scenario_config : scenario_config_type := (
        -- ── Scenari base (0-8) ─────────────────────────────────────────────
        -- Scenario 0: INSERT task=1 prio=1  → RAM: [00000001, 00000101]
        (task_id => "000001", task_priority => "01", op => "10",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),
        -- Scenario 1: op=11 (clear)         → RAM: [00000000]
        (task_id => "000000", task_priority => "00", op => "11",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),
        -- Scenario 2: INSERT task=1 prio=1  → RAM: [00000001, 00000101]
        (task_id => "000001", task_priority => "01", op => "10",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),
        -- Scenario 3: INSERT task=2 prio=1  → RAM: [00000010, 00000101, 00001001]
        (task_id => "000010", task_priority => "01", op => "10",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),
        -- Scenario 4: INSERT task=3 prio=2  → RAM: [00000011, 00000101, 00001001, 00001110]
        (task_id => "000011", task_priority => "10", op => "10",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),
        -- Scenario 5: INSERT task=4 prio=0  → RAM: [00000100, 00010000, 00000101, 00001001, 00001110]
        (task_id => "000100", task_priority => "00", op => "10",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),
        -- Scenario 6: REMOVE HEAD           → RAM: [00000011, 00000101, 00001001, 00001110]
        (task_id => "000000", task_priority => "00", op => "01",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),
        -- Scenario 7: INC PRIORITY          → RAM: [00000011, 00000110, 00001010, 00001111]
        (task_id => "000000", task_priority => "00", op => "00",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),
        -- Scenario 8: INC PRIORITY          → RAM: [00000011, 00000111, 00001011, 00001111]
        (task_id => "000000", task_priority => "00", op => "00",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),

        -- ── Reset test R1 (scenario 9): rst in IDLE ────────────────────────
        -- Coda prima: [3, 00000111, 00001011, 00001111]
        -- rst asincrono PRIMA di avviare qualsiasi op (IDLE)
        -- Recovery: INSERT task=5 prio=1 → RAM: [00000001, 00010101]
        (task_id => "000000", task_priority => "00", op => "00",  -- pre-rst non usata
         is_reset_test => true,  rst_after_clks => 0,
         rec_task_id => "000101", rec_priority => "01", rec_op => "10"),

        -- ── Reset test R2 (scenario 10): rst al 3° fronte (INC_READ) ───────
        -- Coda prima: [1, 00010101]  (task=5, prio=1)
        -- Op avviata e interrotta: INC PRIORITY (op=00)
        -- Al 3° fronte la FSM è in INC_READ → rst asincrono
        -- Recovery: INSERT task=10 prio=2 → RAM: [00000001, 00101010]
        (task_id => "000000", task_priority => "00", op => "00",
         is_reset_test => true,  rst_after_clks => 3,
         rec_task_id => "001010", rec_priority => "10", rec_op => "10"),

        -- ── Reset test R3 (scenario 11): rst al 4° fronte (INSERT_SCAN_HOLD)
        -- Coda prima: [1, 00101010]  (task=10, prio=2)
        -- Op avviata e interrotta: INSERT task=63 prio=1 (scan troverebbe pos 1 → shift)
        -- Al 4° fronte la FSM è in INSERT_SCAN_HOLD → rst asincrono
        -- Recovery: INSERT task=21 prio=0 → RAM: [00000001, 01010100]
        (task_id => "111111", task_priority => "01", op => "10",
         is_reset_test => true,  rst_after_clks => 4,
         rec_task_id => "010101", rec_priority => "00", rec_op => "10"),

        -- ── Reset test R4 (scenario 12): rst in stato DONE ─────────────────
        -- Coda prima: [1, 01010100]  (task=21, prio=0)
        -- Op avviata: INSERT task=10 prio=3 → completa, raggiunge DONE
        -- rst_after_clks=15: aspetta rising_edge(done), poi rst asincrono in DONE
        -- Recovery: INSERT task=15 prio=2 → RAM: [00000001, 00111110]
        (task_id => "001010", task_priority => "11", op => "10",
         is_reset_test => true,  rst_after_clks => 15,
         rec_task_id => "001111", rec_priority => "10", rec_op => "10"),

        -- ── Reset test R5 (scenario 13): glitch – 3 impulsi rapidi in IDLE ─
        -- Coda prima: [1, 00111110]  (task=15, prio=2)
        -- rst_after_clks=16: tre impulsi brevi di rst consecutivi, nessuna op avviata
        -- Recovery: INSERT task=51 prio=1 → RAM: [00000001, 11001101]
        (task_id => "000000", task_priority => "00", op => "00",  -- pre-rst non usata
         is_reset_test => true,  rst_after_clks => 16,
         rec_task_id => "110011", rec_priority => "01", rec_op => "10"),

        -- ── Setup per R6 (scenario 14): inserimento di un 2° task ──────────
        -- Coda prima: [1, 11001101]  (task=51, prio=1)
        -- INSERT task=2 prio=2 → prio 2 > prio 1 dell'esistente → inserisce in fondo
        -- RAM: [00000010, 11001101, 00001010]
        (task_id => "000010", task_priority => "10", op => "10",
         is_reset_test => false, rst_after_clks => 0,
         rec_task_id => "000000", rec_priority => "00", rec_op => "00"),

        -- ── Reset test R6 (scenario 15): rst al 5° fronte (REMOVE_SHIFT_READ)
        -- Coda prima: [2, 11001101, 00001010]  (task=51 prio=1, task=2 prio=2)
        -- Op avviata e interrotta: REMOVE HEAD (op=01) → con 2 elem genera 1 shift
        -- Al 5° fronte la FSM è in REMOVE_SHIFT_READ → rst asincrono
        -- Recovery: INSERT task=27 prio=1 → RAM: [00000001, 01101101]
        (task_id => "000000", task_priority => "00", op => "01",
         is_reset_test => true,  rst_after_clks => 5,
         rec_task_id => "011011", rec_priority => "01", rec_op => "10")
    );

    type scenario_single_result_type is array (0 to 32) of std_logic_vector(7 downto 0);
    type scenario_result_type is array (0 to 100) of scenario_single_result_type;

    -- Aggiornato: 9 base + 1 setup + 6 reset = 16 voci
    type int_array_t is array (0 to SCENARIO_SIZE - 1) of integer;
    constant CHECK_SIZE_ARRAY : int_array_t := (
        -- Scenari base 0-8:
        2, 1, 2, 3, 4, 5, 4, 4, 4,
        -- R1:    RAM=[00000001, 00010101]
        2,
        -- R2:    RAM=[00000001, 00101010]
        2,
        -- R3:    RAM=[00000001, 01010100]
        2,
        -- R4:    RAM=[00000001, 00111110]
        2,
        -- R5:    RAM=[00000001, 11001101]
        2,
        -- Setup: RAM=[00000010, 11001101, 00001010]
        3,
        -- R6:    RAM=[00000001, 01101101]
        2
    );

    signal scenario_result : scenario_result_type := (
        -- Scenari base 0-8 (invariati):
        ( "00000001", "00000101", others => "00000000"),
        ( "00000000", others => "00000000"),
        ( "00000001", "00000101", others => "00000000"),
        ( "00000010", "00000101", "00001001", others => "00000000"),
        ( "00000011", "00000101", "00001001", "00001110", others => "00000000"),
        ( "00000100", "00010000", "00000101", "00001001", "00001110", others => "00000000"),
        ( "00000011", "00000101", "00001001", "00001110", others => "00000000"),
        ( "00000011", "00000110", "00001010", "00001111", others => "00000000"),
        ( "00000011", "00000111", "00001011", "00001111", others => "00000000"),
        -- R1: recovery INSERT task=5 prio=1 → count=1, RAM(1)=000101_01
        ( "00000001", "00010101", others => "00000000"),
        -- R2: recovery INSERT task=10 prio=2 → count=1, RAM(1)=001010_10
        ( "00000001", "00101010", others => "00000000"),
        -- R3: recovery INSERT task=21 prio=0 → count=1, RAM(1)=010101_00
        ( "00000001", "01010100", others => "00000000"),
        -- R4: recovery INSERT task=15 prio=2 → count=1, RAM(1)=001111_10
        ( "00000001", "00111110", others => "00000000"),
        -- R5: recovery INSERT task=51 prio=1 → count=1, RAM(1)=110011_01
        ( "00000001", "11001101", others => "00000000"),
        -- Setup: INSERT task=2 prio=2 dopo [1,11001101] → prio 2>1, in fondo
        --   count=2, RAM(1)=11001101, RAM(2)=000010_10=00001010
        ( "00000010", "11001101", "00001010", others => "00000000"),
        -- R6: recovery INSERT task=27 prio=1 → count=1, RAM(1)=011011_01
        ( "00000001", "01101101", others => "00000000"),
        others => (others => "00000000")
    );

    signal memory_control : std_logic := '0';
    signal first_task_queue : std_logic_vector(5 downto 0);

    component project_reti_logiche is
        port (
        i_clk   : in std_logic;
        i_rst   : in std_logic;
        i_start         : in std_logic;
        i_task_id       : in std_logic_vector(5 downto 0);
        i_task_priority : in std_logic_vector(1 downto 0);
        i_op            : in std_logic_vector(1 downto 0);
        o_done     : out std_logic;
        o_task_id  : out std_logic_vector(5 downto 0);
        o_mem_addr : out std_logic_vector(15 downto 0);
        i_mem_data : in std_logic_vector(7 downto 0);
        o_mem_data : out std_logic_vector(7 downto 0);
        o_mem_we   : out std_logic;
        o_mem_en   : out std_logic
        );
    end component project_reti_logiche;

begin
    UUT : project_reti_logiche
    port map(
                i_clk           => tb_clk,
                i_rst           => tb_rst,
                i_start         => tb_start,
                i_task_id       => tb_i_task_id,
                i_task_priority => tb_task_priority,
                i_op            => tb_op,
                o_done          => tb_done,
                o_task_id       => tb_o_task_id,
                o_mem_addr      => exc_o_mem_addr,
                i_mem_data      => tb_i_mem_data,
                o_mem_data      => exc_o_mem_data,
                o_mem_we        => exc_o_mem_we,
                o_mem_en        => exc_o_mem_en
    );

    -- Clock generation
    tb_clk <= not tb_clk after CLOCK_PERIOD/2;

    -- Process related to the memory
    MEM : process (tb_clk)
    begin
        if tb_clk'event and tb_clk = '1' then
            if tb_o_mem_en = '1' then
                if tb_o_mem_we = '1' then
                    RAM(to_integer(unsigned(tb_o_mem_addr))) <= tb_o_mem_data after 1 ns;
                    tb_i_mem_data <= tb_o_mem_data after 1 ns;
                else
                    tb_i_mem_data <= RAM(to_integer(unsigned(tb_o_mem_addr))) after 1 ns;
                end if;
            end if;
        end if;
    end process;

    memory_signal_swapper : process(memory_control, init_o_mem_addr, init_o_mem_data,
                                    init_o_mem_en,  init_o_mem_we,   exc_o_mem_addr,
                                    exc_o_mem_data, exc_o_mem_en, exc_o_mem_we)
    begin
        tb_o_mem_addr <= init_o_mem_addr;
        tb_o_mem_data <= init_o_mem_data;
        tb_o_mem_en   <= init_o_mem_en;
        tb_o_mem_we   <= init_o_mem_we;

        if memory_control = '1' then
            tb_o_mem_addr <= exc_o_mem_addr;
            tb_o_mem_data <= exc_o_mem_data;
            tb_o_mem_en   <= exc_o_mem_en;
            tb_o_mem_we   <= exc_o_mem_we;
        end if;
    end process;

    create_scenario : process
    begin
        wait for 50 ns;

        -- Signal initialization and reset of the component
        tb_start <= '0';
        tb_rst <= '1';

        -- Wait some time for the component to reset...
        wait for 100 ns;

        assert (tb_done = '1') or (tb_done = '0' and RAM(0) = "00000000")
            report "TEST FALLITO CONDIZIONE POST RESET NON VALIDA TB_DONE=" & std_logic'image(tb_done) &" RAM(0)=" & integer'image(to_integer(unsigned(RAM(0)))) severity failure;

        tb_rst <= '0';
        memory_control <= '1';  -- Memory controlled by the component

        wait until falling_edge(tb_done);

        assert RAM(0) = "00000000" report "TEST FALLITO @ OFFSET=0 expected=0 actual=" & integer'image(to_integer(unsigned(RAM(0)))) severity failure;

        wait until falling_edge(tb_clk);

        for i in 0 to SCENARIO_SIZE - 1 loop
            if i > 0 then
                first_task_queue <= scenario_result(i-1)(1)(7 downto 2);
            end if;

            if not scenario_config(i).is_reset_test then
                -- ── Esecuzione normale (identica al TB originale) ─────────────
                tb_op            <= scenario_config(i).op;
                tb_i_task_id     <= scenario_config(i).task_id;
                tb_task_priority <= scenario_config(i).task_priority;
                tb_start         <= '1';

                wait until rising_edge(tb_done);
                tb_start <= '0';

                if scenario_config(i).op = "01" then
                    assert first_task_queue = tb_o_task_id
                        report "TEST FALLITO @ STEP=" & integer'image(i) &
                               " expected task_id=" & integer'image(to_integer(unsigned(first_task_queue))) &
                               " actual task_id="   & integer'image(to_integer(unsigned(tb_o_task_id)))
                        severity failure;
                end if;

                wait until falling_edge(tb_done);
                wait until falling_edge(tb_clk);

            else
                -- ── Test di reset asincrono ───────────────────────────────────
                report ">>> Inizio reset test @ STEP=" & integer'image(i);

                if scenario_config(i).rst_after_clks = 0 then
                    -- ── R1: rst mentre la FSM è in IDLE (nessuna op avviata) ──
                    -- Offset di CLOCK/3 rispetto al falling edge corrente: il rst
                    -- cade lontano da qualsiasi fronte di clock → asincrono garantito.
                    wait for CLOCK_PERIOD / 3;
                    tb_rst <= '1';
                    -- Verifica asincronità: o_done deve salire ENTRO 2 ns, senza
                    -- attendere il prossimo fronte di clock.
                    wait for 2 ns;
                    assert tb_done = '1'
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": o_done non '1' subito dopo rst in IDLE " &
                               "(il reset NON e' asincrono)"
                        severity failure;
                    -- Lascia il rst attivo per 3 cicli interi: la RAM sincrona
                    -- latcherà la scrittura 0→RAM(0) al prossimo fronte di salita.
                    wait for CLOCK_PERIOD * 3;
                    assert RAM(0) = "00000000"
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": RAM(0) non azzerato dopo reset. Valore=" &
                               integer'image(to_integer(unsigned(RAM(0))))
                        severity failure;
                    tb_rst <= '0';

                elsif scenario_config(i).rst_after_clks = 15 then
                    -- ── R4: avvia l'op, aspetta DONE, poi rst nello stato DONE ─
                    tb_op            <= scenario_config(i).op;
                    tb_i_task_id     <= scenario_config(i).task_id;
                    tb_task_priority <= scenario_config(i).task_priority;
                    tb_start         <= '1';
                    wait until rising_edge(tb_done);
                    tb_start <= '0';
                    -- Siamo in DONE; offset CLOCK/3 dopo il fronte di salita di done.
                    wait for CLOCK_PERIOD / 3;
                    tb_rst <= '1';
                    wait for 2 ns;
                    -- In DONE o_done='1', in RESET o_done='1' → rimane alto.
                    assert tb_done = '1'
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": o_done non '1' durante rst in stato DONE"
                        severity failure;
                    wait for CLOCK_PERIOD * 2;
                    assert RAM(0) = "00000000"
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": RAM(0) non azzerato dopo reset in DONE. Valore=" &
                               integer'image(to_integer(unsigned(RAM(0))))
                        severity failure;
                    tb_rst <= '0';

                elsif scenario_config(i).rst_after_clks = 16 then
                    -- ── R5: glitch – 3 impulsi brevi in IDLE ─────────────────
                    -- Impulso 1 (3 ns): cade tra falling e il prossimo rising → no latch.
                    -- Impulso 2 (3 ns): analogo.
                    -- Impulso 3 (1 ciclo intero): garantisce almeno un fronte di salita
                    --   con rst='1', quindi RAM(0) viene scritto a 0.
                    wait for CLOCK_PERIOD / 5;   -- 4 ns dopo falling edge
                    tb_rst <= '1';
                    wait for 3 ns;
                    assert tb_done = '1'
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": o_done non '1' al 1° impulso glitch"
                        severity failure;
                    tb_rst <= '0';
                    wait for 4 ns;
                    tb_rst <= '1';
                    wait for 3 ns;
                    assert tb_done = '1'
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": o_done non '1' al 2° impulso glitch"
                        severity failure;
                    tb_rst <= '0';
                    wait for 4 ns;
                    tb_rst <= '1';
                    wait for CLOCK_PERIOD;
                    assert RAM(0) = "00000000"
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": RAM(0) non azzerato dopo glitch multipli. Valore=" &
                               integer'image(to_integer(unsigned(RAM(0))))
                        severity failure;
                    tb_rst <= '0';

                else
                    -- ── R2 / R3 / R6: avvia la pre-rst op, aspetta N fronti di ─
                    --    salita del clock, poi rst asincrono a CLOCK/3 dall'ultimo
                    --    fronte → rst garantito a metà ciclo.
                    tb_op            <= scenario_config(i).op;
                    tb_i_task_id     <= scenario_config(i).task_id;
                    tb_task_priority <= scenario_config(i).task_priority;
                    tb_start         <= '1';
                    for k in 1 to scenario_config(i).rst_after_clks loop
                        wait until rising_edge(tb_clk);
                    end loop;
                    wait for CLOCK_PERIOD / 3;
                    tb_rst   <= '1';
                    tb_start <= '0';
                    wait for 2 ns;
                    assert tb_done = '1'
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": o_done non '1' subito dopo rst a meta' operazione " &
                               "(il reset NON e' asincrono)"
                        severity failure;
                    wait for CLOCK_PERIOD * 3;
                    assert RAM(0) = "00000000"
                        report "RESET TEST FALLITO @ STEP=" & integer'image(i) &
                               ": RAM(0) non azzerato dopo reset. Valore=" &
                               integer'image(to_integer(unsigned(RAM(0))))
                        severity failure;
                    tb_rst <= '0';
                end if;

                -- Attende che il componente torni in IDLE dopo il rilascio di rst
                -- (FSM: RESET→IDLE al prossimo fronte → o_done scende).
                wait until falling_edge(tb_done);
                wait until falling_edge(tb_clk);

                -- ── Operazione di recovery: verifica che il componente sia ────
                --    pienamente operativo dopo il reset.
                tb_op            <= scenario_config(i).rec_op;
                tb_i_task_id     <= scenario_config(i).rec_task_id;
                tb_task_priority <= scenario_config(i).rec_priority;
                tb_start         <= '1';
                wait until rising_edge(tb_done);
                tb_start <= '0';
                wait until falling_edge(tb_done);
                wait until falling_edge(tb_clk);

            end if;

            -- Check memory contents (comune a scenari normali e reset)
            for j in 0 to CHECK_SIZE_ARRAY(i) - 1 loop
                assert RAM(j) = scenario_result(i)(j)
                    report "TEST FALLITO @ STEP=" & integer'image(i) &
                           " OFFSET=" & integer'image(j) &
                           " expected=" & integer'image(to_integer(unsigned(scenario_result(i)(j)))) &
                           " actual="   & integer'image(to_integer(unsigned(RAM(j))))
                    severity failure;
            end loop;
            report "Test step " & integer'image(i) & " OK.";
        end loop;

        assert false report "Simulation Ended! TEST PASSATO (SCENARI BASE + RESET ASINCRONO)" severity failure;
    end process;

end architecture;
