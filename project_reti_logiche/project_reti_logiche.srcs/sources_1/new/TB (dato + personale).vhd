-- TB COMPLETO PER IL PROGETTO RETI LOGICHE (PERSONALE + CASI DOCENTI)
-- Commentato per spiegare cosa fa ogni test

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_project_reti_logiche is
end tb_project_reti_logiche;

architecture tb_arch of tb_project_reti_logiche is

    -- Costanti generali
    constant CLOCK_PERIOD : time := 20 ns;

    -- Segnali generali verso UUT
    signal tb_clk : std_logic := '0';
    signal tb_rst, tb_start, tb_done : std_logic;
    signal tb_i_task_id, tb_o_task_id : std_logic_vector(5 downto 0);
    signal tb_task_priority, tb_op : std_logic_vector(1 downto 0);
    signal tb_i_mem_data, tb_o_mem_data : std_logic_vector(7 downto 0);
    signal tb_o_mem_addr : std_logic_vector(15 downto 0);
    signal tb_o_mem_we, tb_o_mem_en : std_logic;

    -- RAM per simulazione memoria
    type ram_type is array (0 to 65535) of std_logic_vector(7 downto 0);
    signal RAM : ram_type := (others => (others => '0'));

    -- Componente UUT
    component project_reti_logiche is
        port (
            i_clk           : in std_logic;
            i_rst           : in std_logic;
            i_start         : in std_logic;
            i_task_id       : in std_logic_vector(5 downto 0);
            i_task_priority : in std_logic_vector(1 downto 0);
            i_op            : in std_logic_vector(1 downto 0);
            o_done          : out std_logic;
            o_task_id       : out std_logic_vector(5 downto 0);
            o_mem_addr      : out std_logic_vector(15 downto 0);
            i_mem_data      : in std_logic_vector(7 downto 0);
            o_mem_data      : out std_logic_vector(7 downto 0);
            o_mem_we        : out std_logic;
            o_mem_en        : out std_logic
        );
    end component;

begin

    ------------------------------------------------------------------------
    -- Instanziazione UUT
    UUT: project_reti_logiche
    port map (
        i_clk           => tb_clk,
        i_rst           => tb_rst,
        i_start         => tb_start,
        i_task_id       => tb_i_task_id,
        i_task_priority => tb_task_priority,
        i_op            => tb_op,
        o_done          => tb_done,
        o_task_id       => tb_o_task_id,
        o_mem_addr      => tb_o_mem_addr,
        i_mem_data      => tb_i_mem_data,
        o_mem_data      => tb_o_mem_data,
        o_mem_we        => tb_o_mem_we,
        o_mem_en        => tb_o_mem_en
    );

    ------------------------------------------------------------------------
    -- Generatore di clock
    tb_clk <= not tb_clk after CLOCK_PERIOD/2;

    ------------------------------------------------------------------------
    -- Processo memoria: scrittura/lettura RAM
    MEM_PROCESS: process(tb_clk)
    begin
        if rising_edge(tb_clk) then
            if tb_o_mem_en = '1' then
                if tb_o_mem_we = '1' then
                    RAM(to_integer(unsigned(tb_o_mem_addr))) <= tb_o_mem_data after 1 ns;
                    tb_i_mem_data <= tb_o_mem_data after 1 ns;  -- read-through
                else
                    tb_i_mem_data <= RAM(to_integer(unsigned(tb_o_mem_addr))) after 1 ns;
                end if;
            end if;
        end if;
    end process;

    ------------------------------------------------------------------------
    -- Testbench principale: casi docenti + casi personali
    TEST_PROCESS: process
        -- Variabili locali
        variable v_first_task : std_logic_vector(5 downto 0);
        variable i,j,k : integer;
    begin

        --------------------------------------------------------------------
        -- RESET iniziale
        tb_rst <= '1';
        tb_start <= '0';
        wait for 100 ns;
        tb_rst <= '0';

        wait until tb_done = '0';  -- attendi che UUT esca da reset

        --------------------------------------------------------------------
        -- CASI DOCENTI (come esempio)
        -- Per ogni scenario si setta task_id, priority, op e si parte
        type scenario_t is record
            task_id : std_logic_vector(5 downto 0);
            task_priority : std_logic_vector(1 downto 0);
            op : std_logic_vector(1 downto 0);
        end record;
        type scenario_array_t is array (0 to 8) of scenario_t;

        constant DOCENTI_SCENARIOS : scenario_array_t := (
            (task_id => "000001", task_priority => "01", op => "10"),
            (task_id => "000000", task_priority => "00", op => "11"),
            (task_id => "000001", task_priority => "01", op => "10"),
            (task_id => "000010", task_priority => "01", op => "10"),
            (task_id => "000011", task_priority => "10", op => "10"),
            (task_id => "000100", task_priority => "00", op => "10"),
            (task_id => "000000", task_priority => "00", op => "01"),
            (task_id => "000000", task_priority => "00", op => "00"),
            (task_id => "000000", task_priority => "00", op => "00")
        );

        -- Esecuzione casi docenti
        for i in 0 to 8 loop
            tb_i_task_id <= DOCENTI_SCENARIOS(i).task_id;
            tb_task_priority <= DOCENTI_SCENARIOS(i).task_priority;
            tb_op <= DOCENTI_SCENARIOS(i).op;
            tb_start <= '1';
            wait until rising_edge(tb_done);
            tb_start <= '0';
            wait until falling_edge(tb_done);

            report "Casi docenti step " & integer'image(i) & " completato" severity note;
        end loop;

        --------------------------------------------------------------------
        -- CASI PERSONALI

        -- Test 1: inserimento fino a MAX_TASKS
        for k in 1 to 31 loop
            tb_i_task_id <= std_logic_vector(to_unsigned(k,6));
            tb_task_priority <= "00";
            tb_op <= "10";  -- inserimento ordinato
            tb_start <= '1';
            wait until rising_edge(tb_done);
            tb_start <= '0';
            wait until falling_edge(tb_done);
        end loop;
        report "Test personale 1 (MAX_TASKS) completato" severity note;

        -- Test 2: rimozione da lista vuota
        tb_op <= "11"; -- svuota lista
        tb_start <= '1';
        wait until rising_edge(tb_done);
        tb_start <= '0';
        wait until falling_edge(tb_done);

        tb_op <= "01"; -- rimuovi primo task
        tb_start <= '1';
        wait until rising_edge(tb_done);
        tb_start <= '0';
        wait until falling_edge(tb_done);
        assert tb_o_task_id = "000000"
            report "Test personale 2 fallito: rimozione da lista vuota" severity failure;
        report "Test personale 2 OK" severity note;

        -- Test 3: saturazione priorità
        for k in 1 to 5 loop
            tb_i_task_id <= std_logic_vector(to_unsigned(k,6));
            tb_task_priority <= "11"; -- priorità massima
            tb_op <= "10";  -- inserimento ordinato
            tb_start <= '1';
            wait until rising_edge(tb_done);
            tb_start <= '0';
            wait until falling_edge(tb_done);
        end loop;

        tb_op <= "00"; -- incremento priorità
        tb_start <= '1';
        wait until rising_edge(tb_done);
        tb_start <= '0';
        wait until falling_edge(tb_done);

        for k in 1 to 5 loop
            assert RAM(k)(1 downto 0) = "11"
                report "Test personale 3 fallito: saturazione priorità" severity failure;
        end loop;
        report "Test personale 3 OK" severity note;

        -- Test 4: svuota lista piena
        tb_op <= "11"; -- svuota lista
        tb_start <= '1';
        wait until rising_edge(tb_done);
        tb_start <= '0';
        wait until falling_edge(tb_done);

        for k in 0 to 31 loop
            assert RAM(k) = (others => '0')
                report "Test personale 4 fallito: svuota lista piena" severity failure;
        end loop;
        report "Test personale 4 OK" severity note;

        --------------------------------------------------------------------
        -- FINE SIMULAZIONE
        report "SIMULAZIONE COMPLETA: TUTTI I TEST PASSATI" severity note;
        wait;
    end process;

end tb_arch;
