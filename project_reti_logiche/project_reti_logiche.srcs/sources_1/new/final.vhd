library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity project_reti_logiche is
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
end project_reti_logiche;

architecture Behavioral of project_reti_logiche is
    constant MAX_TASKS : integer := 63;

    type state_type is (S_RST, S_IDLE, S_BUSY, S_DONE);
    type busy_phase_type is (
        BP_APPLY,
        BP_INC_LOOP,
        BP_REMOVE_SHIFT,
        BP_INSERT_SCAN,
        BP_INSERT_SHIFT,
        BP_INSERT_WRITE,
        BP_WRITE_COUNT,
        BP_WRITE_TASKS
    );
    type task_array_t is array (1 to MAX_TASKS) of std_logic_vector(7 downto 0);

    signal next_state, current_state : state_type;

    signal op            : std_logic_vector(1 downto 0) := (others => '0');
    signal task_id       : std_logic_vector(5 downto 0) := (others => '0');
    signal task_priority : std_logic_vector(1 downto 0) := (others => '0');
    signal out_task_id   : std_logic_vector(5 downto 0) := (others => '0');

    signal task_list     : task_array_t := (others => (others => '0'));
    signal task_count    : integer range 0 to MAX_TASKS := 0;
    signal write_index   : integer range 0 to MAX_TASKS := 0;
    signal insert_pos    : integer range 1 to MAX_TASKS := 1;
    signal scan_index    : integer range 1 to MAX_TASKS := 1;
    signal shift_index   : integer range 0 to MAX_TASKS := 0;
    signal busy_phase    : busy_phase_type := BP_APPLY;

    signal rst_done      : std_logic := '0';
    signal op_done       : std_logic := '0';

    signal op_n            : std_logic_vector(1 downto 0);
    signal task_id_n       : std_logic_vector(5 downto 0);
    signal task_priority_n : std_logic_vector(1 downto 0);
    signal out_task_id_n   : std_logic_vector(5 downto 0);

    signal task_list_n     : task_array_t;
    signal task_count_n    : integer range 0 to MAX_TASKS;
    signal write_index_n   : integer range 0 to MAX_TASKS;
    signal insert_pos_n    : integer range 1 to MAX_TASKS;
    signal scan_index_n    : integer range 1 to MAX_TASKS;
    signal shift_index_n   : integer range 0 to MAX_TASKS;
    signal busy_phase_n    : busy_phase_type;

    signal rst_done_n      : std_logic;
    signal op_done_n       : std_logic;
begin
    o_task_id <= out_task_id;

    delta : process(current_state)
    begin
        o_done <= '0';
        case current_state is
            when S_RST =>
                o_done <= '1';
            when S_DONE =>
                o_done <= '1';
            when others =>
                null;
        end case;
    end process;

    lambda : process(current_state, i_start, rst_done, op_done)
    begin
        next_state <= current_state;
        case current_state is
            when S_RST =>
                if rst_done = '1' then
                    next_state <= S_IDLE;
                end if;
            when S_IDLE =>
                if i_start = '1' then
                    next_state <= S_BUSY;
                end if;
            when S_BUSY =>
                if op_done = '1' then
                    next_state <= S_DONE;
                end if;
            when S_DONE =>
                if i_start = '0' then
                    next_state <= S_IDLE;
                end if;
            when others =>
                next_state <= S_IDLE;
        end case;
    end process;

    mem_control : process(current_state, busy_phase, task_count, write_index, task_list)
    begin
        o_mem_en   <= '0';
        o_mem_we   <= '0';
        o_mem_addr <= (others => '0');
        o_mem_data <= (others => '0');

        if current_state = S_RST then
            o_mem_en   <= '1';
            o_mem_we   <= '1';
            o_mem_addr <= (others => '0');
            o_mem_data <= (others => '0');
        elsif current_state = S_BUSY then
            case busy_phase is
                when BP_WRITE_COUNT =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');
                    o_mem_data <= std_logic_vector(to_unsigned(task_count, 8));
                when BP_WRITE_TASKS =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(write_index, 16));
                    o_mem_data <= task_list(write_index);
                when others =>
                    null;
            end case;
        end if;
    end process;

    state_register : process(i_clk, i_rst)
    begin
        if i_rst = '1' then
            current_state <= S_RST;
        elsif rising_edge(i_clk) then
            current_state <= next_state;
        end if;
    end process;

    datapath_comb : process(
        current_state, i_start, i_op, i_task_id, i_task_priority,
        op_done, busy_phase, task_list, task_count, write_index,
        insert_pos, scan_index, shift_index,
        op, task_id, task_priority, out_task_id
    )
        variable v_list       : task_array_t;
        variable v_count      : integer range 0 to MAX_TASKS;
    begin
        op_n            <= op;
        task_id_n       <= task_id;
        task_priority_n <= task_priority;
        out_task_id_n   <= out_task_id;
        task_list_n     <= task_list;
        task_count_n    <= task_count;
        write_index_n   <= write_index;
        insert_pos_n    <= insert_pos;
        scan_index_n    <= scan_index;
        shift_index_n   <= shift_index;
        busy_phase_n    <= busy_phase;
        rst_done_n      <= '0';
        op_done_n       <= '0';

        if current_state = S_RST then
            task_count_n  <= 0;
            write_index_n <= 0;
            insert_pos_n  <= 1;
            scan_index_n  <= 1;
            shift_index_n <= 0;
            busy_phase_n  <= BP_APPLY;
            out_task_id_n <= (others => '0');
            rst_done_n    <= '1';
        end if;

        if current_state = S_IDLE and i_start = '1' then
            op_n            <= i_op;
            task_id_n       <= i_task_id;
            task_priority_n <= i_task_priority;
            out_task_id_n   <= (others => '0');
            write_index_n   <= 0;
            insert_pos_n    <= 1;
            scan_index_n    <= 1;
            shift_index_n   <= 0;
            busy_phase_n    <= BP_APPLY;
        end if;

        if current_state = S_BUSY and op_done = '0' then
            case busy_phase is
                when BP_APPLY =>
                    v_list  := task_list;
                    v_count := task_count;

                    case op is
                        when "00" =>
                            if v_count = 0 then
                                write_index_n <= 0;
                                busy_phase_n  <= BP_WRITE_COUNT;
                            else
                                scan_index_n <= 1;
                                busy_phase_n <= BP_INC_LOOP;
                            end if;

                        when "01" =>
                            if v_count = 0 then
                                out_task_id_n <= (others => '0');
                                write_index_n <= 0;
                                busy_phase_n  <= BP_WRITE_COUNT;
                            else
                                out_task_id_n <= v_list(1)(7 downto 2);
                                shift_index_n <= 1;
                                busy_phase_n  <= BP_REMOVE_SHIFT;
                            end if;

                        when "10" =>
                            if (task_id /= "000000") and (v_count < MAX_TASKS) then
                                insert_pos_n  <= v_count + 1;
                                scan_index_n  <= 1;
                                shift_index_n <= v_count;
                                write_index_n <= 0;
                                busy_phase_n  <= BP_INSERT_SCAN;
                            else
                                write_index_n <= 0;
                                busy_phase_n  <= BP_WRITE_COUNT;
                            end if;

                        when "11" =>
                            task_count_n  <= 0;
                            write_index_n <= 0;
                            busy_phase_n  <= BP_WRITE_COUNT;

                        when others =>
                            write_index_n <= 0;
                            busy_phase_n  <= BP_WRITE_COUNT;
                    end case;

                when BP_INC_LOOP =>
                    if scan_index <= task_count then
                        v_list := task_list;

                        if v_list(scan_index)(1 downto 0) /= "11" then
                            v_list(scan_index)(1 downto 0) :=
                                std_logic_vector(unsigned(v_list(scan_index)(1 downto 0)) + 1);
                        end if;

                        task_list_n <= v_list;

                        if scan_index = task_count then
                            scan_index_n <= 1;
                            write_index_n <= 0;
                            busy_phase_n <= BP_WRITE_COUNT;
                        else
                            scan_index_n <= scan_index + 1;
                        end if;
                    else
                        scan_index_n <= 1;
                        write_index_n <= 0;
                        busy_phase_n <= BP_WRITE_COUNT;
                    end if;

                when BP_REMOVE_SHIFT =>
                    if shift_index < task_count then
                        v_list := task_list;
                        v_list(shift_index) := v_list(shift_index + 1);
                        task_list_n <= v_list;
                        shift_index_n <= shift_index + 1;
                    else
                        task_count_n  <= task_count - 1;
                        shift_index_n <= 0;
                        write_index_n <= 0;
                        busy_phase_n  <= BP_WRITE_COUNT;
                    end if;

                when BP_INSERT_SCAN =>
                    if scan_index <= task_count then
                        if unsigned(task_list(scan_index)(1 downto 0)) > unsigned(task_priority) then
                            insert_pos_n  <= scan_index;
                            shift_index_n <= task_count;
                            busy_phase_n  <= BP_INSERT_SHIFT;
                        else
                            scan_index_n <= scan_index + 1;
                        end if;
                    else
                        shift_index_n <= task_count;
                        busy_phase_n  <= BP_INSERT_SHIFT;
                    end if;

                when BP_INSERT_SHIFT =>
                    if (shift_index >= insert_pos) and (shift_index > 0) then
                        v_list := task_list;
                        v_list(shift_index + 1) := v_list(shift_index);
                        task_list_n <= v_list;

                        if shift_index = insert_pos then
                            busy_phase_n <= BP_INSERT_WRITE;
                        else
                            shift_index_n <= shift_index - 1;
                        end if;
                    else
                        busy_phase_n <= BP_INSERT_WRITE;
                    end if;

                when BP_INSERT_WRITE =>
                    v_list := task_list;
                    v_list(insert_pos) := task_id & task_priority;
                    task_list_n   <= v_list;
                    task_count_n  <= task_count + 1;
                    write_index_n <= 0;
                    busy_phase_n  <= BP_WRITE_COUNT;

                when BP_WRITE_COUNT =>
                    if task_count = 0 then
                        op_done_n     <= '1';
                        write_index_n <= 0;
                        busy_phase_n  <= BP_APPLY;
                    else
                        write_index_n <= 1;
                        busy_phase_n  <= BP_WRITE_TASKS;
                    end if;

                when BP_WRITE_TASKS =>
                    if write_index >= task_count then
                        op_done_n     <= '1';
                        write_index_n <= 0;
                        busy_phase_n  <= BP_APPLY;
                    else
                        write_index_n <= write_index + 1;
                    end if;
            end case;
        end if;
    end process;

    datapath_register : process(i_clk, i_rst)
    begin
        if i_rst = '1' then
            op            <= (others => '0');
            task_id       <= (others => '0');
            task_priority <= (others => '0');
            out_task_id   <= (others => '0');
            task_count    <= 0;
            write_index   <= 0;
            insert_pos    <= 1;
            scan_index    <= 1;
            shift_index   <= 0;
            busy_phase    <= BP_APPLY;
            rst_done      <= '0';
            op_done       <= '0';
        elsif rising_edge(i_clk) then
            op            <= op_n;
            task_id       <= task_id_n;
            task_priority <= task_priority_n;
            out_task_id   <= out_task_id_n;
            task_list     <= task_list_n;
            task_count    <= task_count_n;
            write_index   <= write_index_n;
            insert_pos    <= insert_pos_n;
            scan_index    <= scan_index_n;
            shift_index   <= shift_index_n;
            busy_phase    <= busy_phase_n;
            rst_done      <= rst_done_n;
            op_done       <= op_done_n;
        end if;
    end process;

end Behavioral;
