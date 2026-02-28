library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_project_reti_logiche_new is
end tb_project_reti_logiche_new;

architecture tb_arch of tb_project_reti_logiche_new is

    constant CLOCK_PERIOD : time := 20 ns;

    signal tb_clk           : std_logic := '0';
    signal tb_rst           : std_logic := '0';
    signal tb_start         : std_logic := '0';
    signal tb_done          : std_logic;
    signal tb_i_task_id     : std_logic_vector(5 downto 0) := (others => '0');
    signal tb_o_task_id     : std_logic_vector(5 downto 0);
    signal tb_task_priority : std_logic_vector(1 downto 0) := (others => '0');
    signal tb_op            : std_logic_vector(1 downto 0) := (others => '0');

    signal tb_o_mem_addr : std_logic_vector(15 downto 0);
    signal tb_o_mem_data : std_logic_vector(7 downto 0);
    signal tb_i_mem_data : std_logic_vector(7 downto 0) := (others => '0');
    signal tb_o_mem_we   : std_logic;
    signal tb_o_mem_en   : std_logic;

    type ram_type is array (0 to 65535) of std_logic_vector(7 downto 0);
    signal RAM : ram_type := (others => (others => '0'));

    type scenario_cfg_t is record
        task_id       : std_logic_vector(5 downto 0);
        task_priority : std_logic_vector(1 downto 0);
        op            : std_logic_vector(1 downto 0);
    end record;

    constant SCENARIO_SIZE : integer := 9;
    type scenario_cfg_array_t is array (0 to SCENARIO_SIZE - 1) of scenario_cfg_t;

    constant SCENARIOS : scenario_cfg_array_t := (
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

    type scenario_single_result_t is array (0 to 32) of std_logic_vector(7 downto 0);
    type scenario_result_array_t is array (0 to SCENARIO_SIZE - 1) of scenario_single_result_t;
    type int_array_t is array (0 to SCENARIO_SIZE - 1) of integer;

    constant CHECK_SIZE : int_array_t := (2, 1, 2, 3, 4, 5, 4, 4, 4);

    constant EXPECTED : scenario_result_array_t := (
        ("00000001", "00000101", others => "00000000"),
        ("00000000", others => "00000000"),
        ("00000001", "00000101", others => "00000000"),
        ("00000010", "00000101", "00001001", others => "00000000"),
        ("00000011", "00000101", "00001001", "00001110", others => "00000000"),
        ("00000100", "00010000", "00000101", "00001001", "00001110", others => "00000000"),
        ("00000011", "00000101", "00001001", "00001110", others => "00000000"),
        ("00000011", "00000110", "00001010", "00001111", others => "00000000"),
        ("00000011", "00000111", "00001011", "00001111", others => "00000000")
    );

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

    UUT : project_reti_logiche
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

    tb_clk <= not tb_clk after CLOCK_PERIOD / 2;

    MEM_PROCESS : process(tb_clk)
    begin
        if rising_edge(tb_clk) then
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

    TEST_PROCESS : process
        variable expected_removed_id : std_logic_vector(5 downto 0);
        variable expected_byte       : std_logic_vector(7 downto 0);
    begin
        tb_start <= '0';
        tb_rst   <= '1';
        wait for 100 ns;
        tb_rst   <= '0';

        wait until tb_done = '0';
        assert RAM(0) = "00000000"
            report "RESET FAIL: RAM(0) deve essere 0" severity failure;

        wait until falling_edge(tb_clk);

        -- Casi base presi dal testbench ufficiale (docente).
        for i in 0 to SCENARIO_SIZE - 1 loop
            if i > 0 then
                expected_removed_id := EXPECTED(i - 1)(1)(7 downto 2);
            end if;

            tb_op            <= SCENARIOS(i).op;
            tb_i_task_id     <= SCENARIOS(i).task_id;
            tb_task_priority <= SCENARIOS(i).task_priority;
            tb_start         <= '1';

            wait until rising_edge(tb_done);

            if SCENARIOS(i).op = "01" then
                assert tb_o_task_id = expected_removed_id
                    report "STEP FAIL: o_task_id errato su rimozione" severity failure;
            end if;

            for j in 0 to CHECK_SIZE(i) - 1 loop
                assert RAM(j) = EXPECTED(i)(j)
                    report "STEP FAIL: contenuto RAM non atteso" severity failure;
            end loop;

            tb_start <= '0';
            wait until falling_edge(tb_done);
            wait until falling_edge(tb_clk);
        end loop;

        -- Caso limite 1: DONE deve restare alto finche START resta alto.
        tb_op            <= "11";
        tb_i_task_id     <= (others => '0');
        tb_task_priority <= (others => '0');
        tb_start         <= '1';

        wait until rising_edge(tb_done);
        wait until rising_edge(tb_clk);
        assert tb_done = '1'
            report "EDGE FAIL 1: DONE non resta alto con START alto" severity failure;
        wait until rising_edge(tb_clk);
        assert tb_done = '1'
            report "EDGE FAIL 1: DONE non resta alto con START alto" severity failure;

        tb_start <= '0';
        wait until falling_edge(tb_done);
        wait until falling_edge(tb_clk);
        assert RAM(0) = "00000000"
            report "EDGE FAIL 1: clear non corretto" severity failure;

        -- Caso limite 2: inserimento con coda piena deve essere ignorato.
        for k in 0 to 30 loop
            tb_op            <= "10";
            tb_i_task_id     <= std_logic_vector(to_unsigned(k, 6));
            tb_task_priority <= "01";
            tb_start         <= '1';

            wait until rising_edge(tb_done);
            tb_start <= '0';
            wait until falling_edge(tb_done);
            wait until falling_edge(tb_clk);
        end loop;

        assert RAM(0) = std_logic_vector(to_unsigned(31, 8))
            report "EDGE FAIL 2: task_count deve essere 31" severity failure;

        for k in 0 to 30 loop
            expected_byte := std_logic_vector(to_unsigned(k, 6)) & "01";
            assert RAM(k + 1) = expected_byte
                report "EDGE FAIL 2: contenuto coda piena non atteso" severity failure;
        end loop;

        tb_op            <= "10";
        tb_i_task_id     <= "111111";
        tb_task_priority <= "00";
        tb_start         <= '1';

        wait until rising_edge(tb_done);
        tb_start <= '0';
        wait until falling_edge(tb_done);
        wait until falling_edge(tb_clk);

        assert RAM(0) = std_logic_vector(to_unsigned(31, 8))
            report "EDGE FAIL 2: task_count cambiato dopo insert su coda piena" severity failure;

        for k in 0 to 30 loop
            expected_byte := std_logic_vector(to_unsigned(k, 6)) & "01";
            assert RAM(k + 1) = expected_byte
                report "EDGE FAIL 2: coda cambiata dopo insert su coda piena" severity failure;
        end loop;

        assert false report "Simulation Ended! TEST PASSATO" severity failure;
    end process;

end tb_arch;
