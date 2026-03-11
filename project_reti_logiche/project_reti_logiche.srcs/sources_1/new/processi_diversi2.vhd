library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity project_reti_logiche is
    port (
        i_clk           : in  std_logic;
        i_rst           : in  std_logic;
        i_start         : in  std_logic;
        i_task_id       : in  std_logic_vector(5 downto 0);
        i_task_priority : in  std_logic_vector(1 downto 0);
        i_op            : in  std_logic_vector(1 downto 0);
        o_done          : out std_logic;
        o_task_id       : out std_logic_vector(5 downto 0);
        o_mem_addr      : out std_logic_vector(15 downto 0);
        i_mem_data      : in  std_logic_vector(7 downto 0);
        o_mem_data      : out std_logic_vector(7 downto 0);
        o_mem_we        : out std_logic;
        o_mem_en        : out std_logic
    );
end project_reti_logiche;

architecture Behavioral of project_reti_logiche is
    constant MAX_TASKS : integer := 63;

    type state_type is (S_RST, S_IDLE, S_BUSY, S_DONE);
    type busy_phase_type is (
        BP_REQ_COUNT,
        BP_WAIT_COUNT,
        BP_REQ_LOAD,
        BP_WAIT_LOAD,
        BP_APPLY_OP,
        BP_WRITE_COUNT,
        BP_WRITE_TASK,
        BP_WRITE_TAIL,
        BP_FINISH
    );

    type task_array_t is array (1 to MAX_TASKS) of std_logic_vector(7 downto 0);

    signal current_state : state_type := S_RST;
    signal next_state    : state_type := S_RST;
    signal rst_done      : std_logic := '0';

    signal ctrl_busy        : std_logic := '0';
    signal ctrl_capture_cmd : std_logic := '0';
    signal ctrl_rst_state   : std_logic := '0';

    signal op_reg            : std_logic_vector(1 downto 0) := (others => '0');
    signal task_id_reg       : std_logic_vector(5 downto 0) := (others => '0');
    signal task_priority_reg : std_logic_vector(1 downto 0) := (others => '0');
    signal out_task_id       : std_logic_vector(5 downto 0) := (others => '0');

    signal busy_phase      : busy_phase_type := BP_REQ_COUNT;
    signal task_list       : task_array_t := (others => (others => '0'));
    signal task_count      : integer range 0 to MAX_TASKS := 0;
    signal load_index      : integer range 0 to MAX_TASKS := 0;
    signal write_index     : integer range 0 to MAX_TASKS := 0;
    signal clear_tail      : std_logic := '0';
    signal tail_addr       : integer range 0 to MAX_TASKS := 0;
    signal op_complete_reg : std_logic := '0';

    signal next_op_reg            : std_logic_vector(1 downto 0);
    signal next_task_id_reg       : std_logic_vector(5 downto 0);
    signal next_task_priority_reg : std_logic_vector(1 downto 0);
    signal next_out_task_id       : std_logic_vector(5 downto 0);
    signal next_busy_phase        : busy_phase_type;
    signal next_task_list         : task_array_t;
    signal next_task_count        : integer range 0 to MAX_TASKS;
    signal next_load_index        : integer range 0 to MAX_TASKS;
    signal next_write_index       : integer range 0 to MAX_TASKS;
    signal next_clear_tail        : std_logic;
    signal next_tail_addr         : integer range 0 to MAX_TASKS;
    signal next_op_complete_reg   : std_logic;
begin

    o_task_id <= out_task_id;

    p_ctrl_outputs : process(current_state, i_start)
    begin
        o_done           <= '0';
        ctrl_busy        <= '0';
        ctrl_capture_cmd <= '0';
        ctrl_rst_state   <= '0';

        case current_state is
            when S_RST =>
                o_done         <= '1';
                ctrl_rst_state <= '1';

            when S_IDLE =>
                if i_start = '1' then
                    ctrl_capture_cmd <= '1';
                end if;

            when S_BUSY =>
                ctrl_busy <= '1';

            when S_DONE =>
                o_done <= '1';

            when others =>
                null;
        end case;
    end process;

    p_next_state : process(current_state, i_start, op_complete_reg, rst_done)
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
                if op_complete_reg = '1' then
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

    p_state_register : process(i_clk, i_rst)
    begin
        if i_rst = '1' then
            current_state <= S_RST;
            rst_done      <= '0';

        elsif rising_edge(i_clk) then
            current_state <= next_state;

            if current_state = S_RST then
                rst_done <= '1';
            else
                rst_done <= '0';
            end if;
        end if;
    end process;

    p_datapath_next : process(ctrl_capture_cmd, ctrl_busy, i_start, i_op, i_task_id,
                              i_task_priority, i_mem_data, op_reg, task_id_reg,
                              task_priority_reg, out_task_id, op_complete_reg,
                              busy_phase, task_list, task_count, load_index,
                              write_index, clear_tail, tail_addr)
        variable v_count_from_mem : integer;
        variable v_list           : task_array_t;
        variable v_count          : integer range 0 to MAX_TASKS;
        variable v_insert_pos     : integer range 1 to MAX_TASKS;
    begin
        next_op_reg            <= op_reg;
        next_task_id_reg       <= task_id_reg;
        next_task_priority_reg <= task_priority_reg;
        next_out_task_id       <= out_task_id;
        next_op_complete_reg   <= op_complete_reg;

        next_busy_phase  <= busy_phase;
        next_task_list   <= task_list;
        next_task_count  <= task_count;
        next_load_index  <= load_index;
        next_write_index <= write_index;
        next_clear_tail  <= clear_tail;
        next_tail_addr   <= tail_addr;

        if ctrl_capture_cmd = '1' then
            next_op_reg            <= i_op;
            next_task_id_reg       <= i_task_id;
            next_task_priority_reg <= i_task_priority;
            next_out_task_id       <= (others => '0');
            next_op_complete_reg   <= '0';
            next_busy_phase        <= BP_REQ_COUNT;
            next_load_index        <= 0;
            next_write_index       <= 0;
            next_clear_tail        <= '0';
            next_tail_addr         <= 0;
        end if;

        if ctrl_busy = '1' then
            case busy_phase is
                when BP_REQ_COUNT =>
                    next_busy_phase <= BP_WAIT_COUNT;

                when BP_WAIT_COUNT =>
                    v_count_from_mem := to_integer(unsigned(i_mem_data));
                    if v_count_from_mem > MAX_TASKS then
                        next_task_count <= MAX_TASKS;
                        next_load_index <= 1;
                        next_busy_phase <= BP_REQ_LOAD;

                    elsif v_count_from_mem = 0 then
                        next_task_count <= 0;
                        next_busy_phase <= BP_APPLY_OP;

                    else
                        next_task_count <= v_count_from_mem;
                        next_load_index <= 1;
                        next_busy_phase <= BP_REQ_LOAD;
                    end if;

                when BP_REQ_LOAD =>
                    next_busy_phase <= BP_WAIT_LOAD;

                when BP_WAIT_LOAD =>
                    v_list := task_list;
                    if load_index >= 1 and load_index <= MAX_TASKS then
                        v_list(load_index) := i_mem_data;
                    end if;
                    next_task_list <= v_list;

                    if load_index = task_count then
                        next_busy_phase <= BP_APPLY_OP;
                    else
                        next_load_index <= load_index + 1;
                        next_busy_phase <= BP_REQ_LOAD;
                    end if;

                when BP_APPLY_OP =>
                    v_list := task_list;
                    v_count := task_count;
                    next_clear_tail <= '0';
                    next_tail_addr <= 0;

                    case op_reg is
                        when "00" =>
                            for i in 1 to MAX_TASKS loop
                                if i <= v_count then
                                    if v_list(i)(1 downto 0) /= "11" then
                                        v_list(i)(1 downto 0) := std_logic_vector(unsigned(v_list(i)(1 downto 0)) + 1);
                                    end if;
                                end if;
                            end loop;

                        when "01" =>
                            if v_count = 0 then
                                next_out_task_id <= (others => '0');
                            else
                                next_out_task_id <= v_list(1)(7 downto 2);

                                for i in 1 to MAX_TASKS - 1 loop
                                    if i <= v_count - 1 then
                                        v_list(i) := v_list(i + 1);
                                    end if;
                                end loop;

                                v_list(v_count) := (others => '0');
                                next_clear_tail <= '1';
                                next_tail_addr <= v_count;
                                v_count := v_count - 1;
                            end if;

                        when "10" =>
                            if v_count < MAX_TASKS then
                                v_insert_pos := v_count + 1;

                                for i in 1 to MAX_TASKS loop
                                    if i <= v_count then
                                        if unsigned(v_list(i)(1 downto 0)) > unsigned(task_priority_reg) then
                                            v_insert_pos := i;
                                            exit;
                                        end if;
                                    end if;
                                end loop;

                                for i in MAX_TASKS downto 2 loop
                                    if (i > v_insert_pos) and (i <= v_count + 1) then
                                        v_list(i) := v_list(i - 1);
                                    end if;
                                end loop;

                                v_list(v_insert_pos) := task_id_reg & task_priority_reg;
                                v_count := v_count + 1;
                            end if;

                        when "11" =>
                            v_list := (others => (others => '0'));
                            v_count := 0;

                        when others =>
                            null;
                    end case;

                    next_task_list   <= v_list;
                    next_task_count  <= v_count;
                    next_write_index <= 0;
                    next_busy_phase  <= BP_WRITE_COUNT;

                when BP_WRITE_COUNT =>
                    if task_count = 0 then
                        if clear_tail = '1' then
                            next_busy_phase <= BP_WRITE_TAIL;
                        else
                            next_busy_phase <= BP_FINISH;
                        end if;
                    else
                        next_write_index <= 1;
                        next_busy_phase <= BP_WRITE_TASK;
                    end if;

                when BP_WRITE_TASK =>
                    if write_index >= task_count then
                        if clear_tail = '1' then
                            next_busy_phase <= BP_WRITE_TAIL;
                        else
                            next_busy_phase <= BP_FINISH;
                        end if;
                    else
                        next_write_index <= write_index + 1;
                    end if;

                when BP_WRITE_TAIL =>
                    next_clear_tail <= '0';
                    next_busy_phase <= BP_FINISH;

                when BP_FINISH =>
                    next_op_complete_reg <= '1';
            end case;

        elsif i_start = '0' then
            next_op_complete_reg <= '0';
            next_busy_phase      <= BP_REQ_COUNT;
            next_load_index      <= 0;
            next_write_index     <= 0;
            next_clear_tail      <= '0';
            next_tail_addr       <= 0;
        end if;
    end process;

    p_datapath_registers : process(i_clk, i_rst)
    begin
        if i_rst = '1' then
            op_reg            <= (others => '0');
            task_id_reg       <= (others => '0');
            task_priority_reg <= (others => '0');
            out_task_id       <= (others => '0');
            op_complete_reg   <= '0';

            busy_phase  <= BP_REQ_COUNT;
            task_list   <= (others => (others => '0'));
            task_count  <= 0;
            load_index  <= 0;
            write_index <= 0;
            clear_tail  <= '0';
            tail_addr   <= 0;

        elsif rising_edge(i_clk) then
            op_reg            <= next_op_reg;
            task_id_reg       <= next_task_id_reg;
            task_priority_reg <= next_task_priority_reg;
            out_task_id       <= next_out_task_id;
            op_complete_reg   <= next_op_complete_reg;

            busy_phase  <= next_busy_phase;
            task_list   <= next_task_list;
            task_count  <= next_task_count;
            load_index  <= next_load_index;
            write_index <= next_write_index;
            clear_tail  <= next_clear_tail;
            tail_addr   <= next_tail_addr;
        end if;
    end process;

    p_mem_outputs : process(ctrl_rst_state, ctrl_busy, busy_phase, task_list, task_count,
                            load_index, write_index, tail_addr)
    begin
        o_mem_en   <= '0';
        o_mem_we   <= '0';
        o_mem_addr <= (others => '0');
        o_mem_data <= (others => '0');

        if ctrl_rst_state = '1' then
            o_mem_en   <= '1';
            o_mem_we   <= '1';
            o_mem_addr <= (others => '0');
            o_mem_data <= (others => '0');

        elsif ctrl_busy = '1' then
            case busy_phase is
                when BP_REQ_COUNT =>
                    o_mem_en   <= '1';
                    o_mem_addr <= (others => '0');

                when BP_REQ_LOAD =>
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(load_index, 16));

                when BP_WRITE_COUNT =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');
                    o_mem_data <= std_logic_vector(to_unsigned(task_count, 8));

                when BP_WRITE_TASK =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(write_index, 16));
                    o_mem_data <= task_list(write_index);

                when BP_WRITE_TAIL =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(tail_addr, 16));
                    o_mem_data <= (others => '0');

                when others =>
                    null;
            end case;
        end if;
    end process;

end Behavioral;


