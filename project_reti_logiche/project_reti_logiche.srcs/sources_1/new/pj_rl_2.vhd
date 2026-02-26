library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity 10891378_ is
    port (
        i_clck      : in  std_logic;
        i_rst       : in  std_logic;

        i_start          : in  std_logic;
        i_task_id        : in  std_logic_vector(5 downto 0);
        i_task_priority  : in  std_logic_vector(1 downto 0);
        i_op             : in  std_logic_vector(1 downto 0);

        o_done      : out std_logic;
        o_task_id   : out std_logic_vector(5 downto 0);

        o_mem_addr  : out std_logic_vector(15 downto 0);
        i_mem_data  : in  std_logic_vector(7 downto 0);
        o_mem_data  : out std_logic_vector(7 downto 0);
        o_mem_we    : out std_logic;
        o_mem_en    : out std_logic
    );
end 10891378_;

architecture Behavioral of 10891378_ is

    constant MAX_TASKS : integer := 31;

    type state_type is (
        S_RESET,
        S_IDLE,
        S_LOAD_COUNT,
        S_LOAD_TASKS,
        S_EXECUTE,
        S_WRITE_COUNT,
        S_WRITE_TASKS,
        S_DONE
    );

    type task_array is array (1 to MAX_TASKS) of std_logic_vector(7 downto 0);

    signal state       : state_type;
    signal task_list   : task_array;
    signal task_count  : integer range 0 to MAX_TASKS;
    signal index       : integer range 0 to MAX_TASKS;

    signal op_reg      : std_logic_vector(1 downto 0);
    signal id_reg      : std_logic_vector(5 downto 0);
    signal prio_reg    : std_logic_vector(1 downto 0);

    signal mem_addr    : unsigned(15 downto 0);
    signal mem_data    : std_logic_vector(7 downto 0);

begin

    o_mem_addr <= std_logic_vector(mem_addr);
    o_mem_data <= mem_data;

    process(i_clck, i_rst)

        variable v_list  : task_array;
        variable v_count : integer range 0 to MAX_TASKS;
        variable pos     : integer;
        variable entry   : std_logic_vector(7 downto 0);
        variable found   : boolean;

    begin

        if i_rst = '1' then

            state <= S_RESET;
            task_count <= 0;
            task_list  <= (others => (others => '0'));
            index <= 0;

            o_done <= '1';
            o_task_id <= (others => '0');

            o_mem_en <= '1';
            o_mem_we <= '1';
            mem_addr <= (others => '0');
            mem_data <= (others => '0');

        elsif rising_edge(i_clck) then

            case state is

            ----------------------------------------------------------------
            when S_RESET =>
                -- scrittura iniziale: lista vuota
                o_mem_en <= '1';
                o_mem_we <= '1';
                mem_addr <= (others => '0');
                mem_data <= (others => '0');

                o_done <= '0';
                state <= S_IDLE;

            ----------------------------------------------------------------
            when S_IDLE =>
                o_mem_en <= '0';
                o_mem_we <= '0';

                if i_start = '1' then
                    op_reg   <= i_op;
                    id_reg   <= i_task_id;
                    prio_reg <= i_task_priority;

                    mem_addr <= (others => '0');
                    o_mem_en <= '1';
                    state <= S_LOAD_COUNT;
                end if;

            ----------------------------------------------------------------
            when S_LOAD_COUNT =>
                task_count <= to_integer(unsigned(i_mem_data));
                index <= 1;

                if to_integer(unsigned(i_mem_data)) = 0 then
                    state <= S_EXECUTE;
                else
                    mem_addr <= to_unsigned(1,16);
                    state <= S_LOAD_TASKS;
                end if;

            ----------------------------------------------------------------
            when S_LOAD_TASKS =>
                task_list(index) <= i_mem_data;

                if index = task_count then
                    state <= S_EXECUTE;
                else
                    index <= index + 1;
                    mem_addr <= to_unsigned(index + 1,16);
                end if;

            ----------------------------------------------------------------
            when S_EXECUTE =>

                v_list  := task_list;
                v_count := task_count;
                o_task_id <= (others => '0');

                case op_reg is

                ------------------------------------------------------------
                when "00" =>  -- incremento priorità con saturazione

                    for i in 1 to v_count loop
                        if v_list(i)(1 downto 0) /= "11" then
                            v_list(i)(1 downto 0) :=
                                std_logic_vector(
                                    unsigned(v_list(i)(1 downto 0)) + 1
                                );
                        end if;
                    end loop;

                ------------------------------------------------------------
                when "01" =>  -- rimozione primo

                    if v_count > 0 then

                        o_task_id <= v_list(1)(7 downto 2);

                        for i in 1 to v_count-1 loop
                            v_list(i) := v_list(i+1);
                        end loop;

                        v_list(v_count) := (others => '0');
                        v_count := v_count - 1;

                    end if;

                ------------------------------------------------------------
                when "10" =>  -- inserimento ordinato stabile

                    if v_count < MAX_TASKS then

                        entry := id_reg & prio_reg;
                        pos := v_count + 1;
                        found := false;

                        for i in 1 to v_count loop
                            if (unsigned(v_list(i)(1 downto 0)) >
                                unsigned(prio_reg)) and not found then
                                pos := i;
                                found := true;
                            end if;
                        end loop;

                        for i in v_count downto pos loop
                            v_list(i+1) := v_list(i);
                        end loop;

                        v_list(pos) := entry;
                        v_count := v_count + 1;

                    end if;

                ------------------------------------------------------------
                when "11" =>  -- svuota lista
                    v_count := 0;

                when others =>
                    null;

                end case;

                task_list  <= v_list;
                task_count <= v_count;
                index <= 0;
                state <= S_WRITE_COUNT;

            ----------------------------------------------------------------
            when S_WRITE_COUNT =>

                o_mem_en <= '1';
                o_mem_we <= '1';
                mem_addr <= (others => '0');
                mem_data <= std_logic_vector(to_unsigned(task_count,8));

                if task_count = 0 then
                    state <= S_DONE;
                else
                    index <= 1;
                    state <= S_WRITE_TASKS;
                end if;

            ----------------------------------------------------------------
            when S_WRITE_TASKS =>

                o_mem_en <= '1';
                o_mem_we <= '1';
                mem_addr <= to_unsigned(index,16);
                mem_data <= task_list(index);

                if index = task_count then
                    state <= S_DONE;
                else
                    index <= index + 1;
                end if;

            ----------------------------------------------------------------
            when S_DONE =>

                o_done <= '1';
                o_mem_en <= '0';
                o_mem_we <= '0';

                if i_start = '0' then
                    o_done <= '0';
                    state <= S_IDLE;
                end if;

            end case;
        end if;
    end process;

end Behavioral;
