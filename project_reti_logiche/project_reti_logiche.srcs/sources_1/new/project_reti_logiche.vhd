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

    constant MAX_TASKS : integer := 31;

    type state_t is (
        S_RST_INIT,
        S_RST_WAIT,
        S_IDLE,
        S_APPLY_OP,
        S_WRITE_COUNT,
        S_WRITE_TASKS,
        S_WRITE_WAIT,
        S_DONE_HIGH
    );

    type task_array_t is array (1 to MAX_TASKS) of std_logic_vector(7 downto 0);

    signal current_state : state_t;
    signal task_list     : task_array_t;
    signal task_count    : integer range 0 to MAX_TASKS;
    signal write_index   : integer range 0 to MAX_TASKS;

    signal op_reg        : std_logic_vector(1 downto 0);
    signal id_reg        : std_logic_vector(5 downto 0);
    signal prio_reg      : std_logic_vector(1 downto 0);
    signal out_id_reg    : std_logic_vector(5 downto 0);

begin

    o_task_id <= out_id_reg;

    output_logic : process(current_state, task_count, write_index, task_list)
    begin
        o_done     <= '0';
        o_mem_en   <= '0';
        o_mem_we   <= '0';
        o_mem_addr <= (others => '0');
        o_mem_data <= (others => '0');

        case current_state is
            when S_RST_INIT =>
                o_done     <= '1';
                o_mem_en   <= '1';
                o_mem_we   <= '1';
                o_mem_addr <= (others => '0');
                o_mem_data <= (others => '0');

            when S_RST_WAIT =>
                o_done <= '1';

            when S_WRITE_COUNT =>
                o_mem_en   <= '1';
                o_mem_we   <= '1';
                o_mem_addr <= (others => '0');
                o_mem_data <= std_logic_vector(to_unsigned(task_count, 8));

            when S_WRITE_TASKS =>
                o_mem_en   <= '1';
                o_mem_we   <= '1';
                o_mem_addr <= std_logic_vector(to_unsigned(write_index, 16));
                o_mem_data <= task_list(write_index);

            when S_DONE_HIGH =>
                o_done <= '1';

            when others =>
                null;
        end case;
    end process;

    fsm_datapath : process(i_clk, i_rst)
        variable v_list  : task_array_t;
        variable v_count : integer range 0 to MAX_TASKS;
        variable v_pos   : integer range 1 to MAX_TASKS;
        variable v_entry : std_logic_vector(7 downto 0);
    begin
        if i_rst = '1' then
            current_state <= S_RST_INIT;
            task_list     <= (others => (others => '0'));
            task_count    <= 0;
            write_index   <= 0;
            op_reg        <= (others => '0');
            id_reg        <= (others => '0');
            prio_reg      <= (others => '0');
            out_id_reg    <= (others => '0');

        elsif rising_edge(i_clk) then
            case current_state is

                when S_RST_INIT =>
                    current_state <= S_RST_WAIT;

                when S_RST_WAIT =>
                    current_state <= S_IDLE;

                when S_IDLE =>
                    if i_start = '1' then
                        op_reg        <= i_op;
                        id_reg        <= i_task_id;
                        prio_reg      <= i_task_priority;
                        current_state <= S_APPLY_OP;
                    end if;

                when S_APPLY_OP =>
                    v_list  := task_list;
                    v_count := task_count;
                    out_id_reg <= (others => '0');

                    case op_reg is
                        when "00" =>
                            for i in 1 to MAX_TASKS loop
                                if i <= v_count then
                                    if v_list(i)(1 downto 0) /= "11" then
                                        v_list(i)(1 downto 0) :=
                                            std_logic_vector(unsigned(v_list(i)(1 downto 0)) + 1);
                                    end if;
                                end if;
                            end loop;

                        when "01" =>
                            if v_count > 0 then
                                out_id_reg <= v_list(1)(7 downto 2);
                                for i in 1 to MAX_TASKS - 1 loop
                                    if i <= v_count - 1 then
                                        v_list(i) := v_list(i + 1);
                                    end if;
                                end loop;
                                v_list(v_count) := (others => '0');
                                v_count := v_count - 1;
                            end if;

                        when "10" =>
                            if v_count < MAX_TASKS then
                                v_entry := id_reg & prio_reg;
                                v_pos := v_count + 1;
                                for i in 1 to MAX_TASKS loop
                                    if i <= v_count then
                                        if unsigned(v_list(i)(1 downto 0)) > unsigned(prio_reg) then
                                            v_pos := i;
                                            exit;
                                        end if;
                                    end if;
                                end loop;
                                for i in MAX_TASKS downto 2 loop
                                    if i > v_pos and i <= v_count + 1 then
                                        v_list(i) := v_list(i - 1);
                                    end if;
                                end loop;
                                v_list(v_pos) := v_entry;
                                v_count := v_count + 1;
                            end if;

                        when "11" =>
                            v_count := 0;

                        when others =>
                            null;
                    end case;

                    task_list     <= v_list;
                    task_count    <= v_count;
                    write_index   <= 0;
                    current_state <= S_WRITE_COUNT;

                when S_WRITE_COUNT =>
                    if task_count = 0 then
                        current_state <= S_WRITE_WAIT;
                    else
                        write_index   <= 1;
                        current_state <= S_WRITE_TASKS;
                    end if;

                when S_WRITE_TASKS =>
                    if write_index = task_count then
                        current_state <= S_WRITE_WAIT;
                    else
                        write_index <= write_index + 1;
                    end if;

                when S_WRITE_WAIT =>
                    current_state <= S_DONE_HIGH;

                when S_DONE_HIGH =>
                    if i_start = '0' then
                        current_state <= S_IDLE;
                    end if;

                when others =>
                    current_state <= S_IDLE;

            end case;
        end if;
    end process;

end Behavioral;

