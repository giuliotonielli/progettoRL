library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity project_reti_logiche_fsm_min is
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
end project_reti_logiche_fsm_min;


architecture Behavioral of project_reti_logiche_fsm_min is

    type state_type is (S_RST, S_IDLE, S_BUSY, S_DONE);
    signal next_state, current_state : state_type;

    signal op            : std_logic_vector(1 downto 0) := (others => '0');
    signal task_id       : std_logic_vector(5 downto 0) := (others => '0');
    signal task_priority : std_logic_vector(1 downto 0) := (others => '0');
    signal out_task_id   : std_logic_vector(5 downto 0) := (others => '0');

    signal op_complete     : std_logic;
    signal op_complete_reg : std_logic := '0';

     signal n_ciclo    : integer range 0 to 31 := 0;
     signal task_count : integer range 0 to 63 := 0;
     signal idx        : integer range 0 to 64 := 0;
     signal pos_in     : integer range 0 to 64 := 1;

     signal rst_done    : std_logic  := '0';

begin


    o_task_id  <= out_task_id;
    op_complete <= op_complete_reg;


delta : process(current_state)
    
    begin
        o_done <= '0';
    
        case current_state is
            when S_RST  => o_done <= '1';
    
            when S_DONE => o_done <= '1';

            when others => null;

        end case;
            
    end process;




lambda : process(current_state, i_start, op_complete,rst_done)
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
            current_state <= S_RST;
            rst_done      <= '0';
            op            <= (others => '0');
            task_id       <= (others => '0');
            task_priority <= (others => '0');
    
      
        elsif rising_edge(i_clk) then
            current_state <= next_state;

            if current_state = S_RST then
                rst_done <= '1';
            else 
                rst_done <= '0';
            end if;
                
            if current_state = S_IDLE and i_start = '1' then
                op            <= i_op;
                task_id       <= i_task_id;
                task_priority <= i_task_priority;
            end if;
                
        end if;
    end process;




 memory_gestor : process(current_state, task_priority, task_id,
                            i_mem_data, task_count, pos_in, n_ciclo, idx)
    begin
        o_mem_en   <= '0';
        o_mem_we   <= '0';
        o_mem_addr <= (others => '0');
        o_mem_data <= (others => '0');

        case current_state is

            when S_RST =>
                o_mem_en   <= '1';
                o_mem_we   <= '1';
                o_mem_addr <= (others => '0');
                o_mem_data <= (others => '0');

            when S_BUSY =>

                if n_ciclo = 0 then
                    o_mem_en   <= '1';
                    o_mem_addr <= (others => '0');

                elsif n_ciclo = 2 then
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));

                elsif n_ciclo = 3 then
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));
                    if unsigned(i_mem_data(1 downto 0)) < 3 then
                        o_mem_data <= i_mem_data(7 downto 2)
                                      & std_logic_vector(unsigned(i_mem_data(1 downto 0)) + 1);
                    else
                        o_mem_data <= i_mem_data;   -- gia' a 3, non cambia
                    end if;

                
                elsif n_ciclo = 4 then
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(1, 16));

               
                elsif n_ciclo = 6 then
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(idx + 1, 16));

                
                elsif n_ciclo = 7 then
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));
                    o_mem_data <= i_mem_data;

                
                elsif n_ciclo = 8 then
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(task_count , 16));
                    o_mem_data <= (others => '0');


                elsif n_ciclo = 9 then
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');
                    o_mem_data <= std_logic_vector(to_unsigned(task_count - 1 , 8 ) );

               
                elsif n_ciclo = 10 then
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));

               
                elsif n_ciclo = 12 then
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));

                
                elsif n_ciclo = 13 then
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(idx + 1, 16));
                    o_mem_data <= i_mem_data;

                
                elsif n_ciclo = 14 then
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(pos_in, 16));
                    o_mem_data <= task_id & task_priority;

               
                elsif n_ciclo = 15 then
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');
                    o_mem_data <= std_logic_vector(to_unsigned(task_count + 1, 8));

                
                elsif n_ciclo = 20 then
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');
                    o_mem_data <= (others => '0');

                end if;

            when others => null;
        end case;
    end process;



 datapath_gestor : process(i_clk, i_rst)
     
    begin
        if i_rst = '1' then
            n_ciclo         <= 0;
            task_count      <= 0;
            idx             <= 0;
            pos_in          <= 1;
            out_task_id     <= (others => '0');
            op_complete_reg <= '0';

        elsif rising_edge(i_clk) then

          
            if current_state = S_IDLE and i_start = '1' then
                n_ciclo         <= 0;
                op_complete_reg <= '0';
                out_task_id     <= (others => '0');
            end if;

            if current_state = S_BUSY then

                
                if n_ciclo = 0 then
                    n_ciclo <= 1;

               
                elsif n_ciclo = 1 then
                    task_count <= to_integer(unsigned(i_mem_data));

                    case op is

                        
                        when "00" =>
                            if to_integer(unsigned(i_mem_data)) = 0 then
                                op_complete_reg <= '1';
                                n_ciclo         <= 31;
                            else
                                idx     <= 1;
                                n_ciclo <= 2;
                            end if;

                    
                        when "01" =>
                            if to_integer(unsigned(i_mem_data)) = 0 then
                                out_task_id     <= (others => '0');
                                op_complete_reg <= '1';
                                n_ciclo         <= 31;
                            else
                                n_ciclo <= 4;
                            end if;

                        
                        when "10" =>
                            if to_integer(unsigned(i_mem_data)) = 63 then
                                 op_complete_reg <= '1';
                                 n_ciclo <= 31;

                            elsif to_integer(unsigned(i_mem_data)) = 0 then
                                pos_in  <= 1;
                                n_ciclo <= 14;
                            else
                                idx     <= 1;
                                n_ciclo <= 10;
                            end if;

                    
                        when "11" =>
                            n_ciclo <= 20;

                        when others => null;
                    end case;


                elsif n_ciclo = 2 then
                    n_ciclo <= 3;


                elsif n_ciclo = 3 then
                    if idx = task_count then
                        op_complete_reg <= '1';
                        n_ciclo         <= 31;
                    else
                        idx     <= idx + 1;
                        n_ciclo <= 2;
                    end if;

                        
                elsif n_ciclo = 4 then
                    n_ciclo <= 5;

                elsif n_ciclo = 5 then
                    out_task_id <= i_mem_data(7 downto 2);
                    idx         <= 1;
                    if task_count = 1 then
                        n_ciclo <= 8;   
                    else
                        n_ciclo <= 6;
                    end if;

               
                elsif n_ciclo = 6 then
                    n_ciclo <= 7;

               
                elsif n_ciclo = 7 then
                    if idx = task_count - 1 then
                        n_ciclo <= 8;
                    else
                        idx     <= idx + 1;
                        n_ciclo <= 6;
                    end if;

               
                elsif n_ciclo = 8 then
                      n_ciclo <= 9;


                elsif n_ciclo = 9 then
                      op_complete_reg <= '1';
                      n_ciclo <= 31;


                elsif n_ciclo = 10 then
                    n_ciclo <= 11;

               
                elsif n_ciclo = 11 then
                    if to_integer(unsigned(i_mem_data(1 downto 0))) >
                       to_integer(unsigned(task_priority)) then
                        pos_in  <= idx;
                        idx     <= task_count;  
                        n_ciclo <= 12;
                    elsif idx = task_count then
                        pos_in  <= task_count + 1;  
                        n_ciclo <= 14;
                    else
                        idx     <= idx + 1;
                        n_ciclo <= 10;
                    end if;

               
                elsif n_ciclo = 12 then
                    n_ciclo <= 13;

               
                elsif n_ciclo = 13 then
                    if idx = pos_in then
                        n_ciclo <= 14;
                    else
                        idx     <= idx - 1;
                        n_ciclo <= 12;
                    end if;

              
                elsif n_ciclo = 14 then
                    n_ciclo <= 15;

               
                elsif n_ciclo = 15 then
                    op_complete_reg <= '1';
                    n_ciclo         <= 31;


                elsif n_ciclo = 20 then
                    op_complete_reg <= '1';
                    n_ciclo         <= 31;


                elsif n_ciclo = 31 then
                    null;
                end if;

                    
            end if; 
                
            if current_state = S_DONE and i_start = '0' then
                op_complete_reg <= '0';
                n_ciclo         <= 0;
            end if;

        end if;
    end process;

end Behavioral;


