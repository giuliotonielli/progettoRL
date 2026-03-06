library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity project_reti_logiche_fsm_min is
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
end project_reti_logiche_fsm_min;

architecture Behavioral of project_reti_logiche_fsm_min is
    type state_type is (S_RST, S_IDLE, S_BUSY, S_DONE);

    signal next_state, current_state : state_type;

    signal op           : std_logic_vector(1 downto 0) := (others => '0');
    signal task_id      : std_logic_vector(5 downto 0) := (others => '0');
    signal task_priority: std_logic_vector(1 downto 0) := (others => '0');
    signal out_task_id  : std_logic_vector(5 downto 0) := (others => '0');

    signal op_complete : std_logic;
begin
    o_task_id <= out_task_id;

    op_complete <= '1' when current_state = S_BUSY else '0';

    delta : process(current_state)
    begin
        o_done     <= '0';
        o_mem_en   <= '0';
        o_mem_we   <= '0';
        o_mem_addr <= (others => '0');
        o_mem_data <= (others => '0');

        case current_state is
            when S_RST =>
                o_done     <= '1';
                o_mem_en   <= '1';
                o_mem_we   <= '1';
                o_mem_addr <= (others => '0');
                o_mem_data <= (others => '0');

            when S_DONE =>
                o_done <= '1';

            when others =>
                null;
        end case;
    end process;
          
          
          
    lambda : process(current_state, i_start, op_complete)
    begin
        -- Next-state function: defines next_state from current_state and inputs.
        next_state <= current_state;

        case current_state is
            when S_RST =>
                next_state <= S_IDLE;

            when S_IDLE =>
                if i_start = '1' then
                    next_state <= S_BUSY;
                end if;

            when S_BUSY =>
                if op_complete = '1' then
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
          
          
          
    state_register : process(i_clk, i_rst)
    begin
        if i_rst = '1' then
            current_state      <= S_RST;
            op            <= (others => '0');
            task_id       <= (others => '0');
            task_priority <= (others => '0');
            out_task_id   <= (others => '0');
        elsif rising_edge(i_clk) then
            current_state <= next_state;

            if current_state = S_IDLE and i_start = '1' then
                op           <= i_op;
                task_id      <= i_task_id;
                task_priority<= i_task_priority;
            end if;

            if current_state = S_BUSY and op_complete = '1' then
                case op is
                    when "01" =>
                        out_task_id<= task_id;
                    when others =>
                        out_task_id<= out_task_id;
                end case;
            end if;
        end if;
    end process;

    
          
    memory_gestor : process(i_clk)
    begin









    end process;



    datapath_gestor : process()
    begin








    end process;



    
              

end Behavioral;
