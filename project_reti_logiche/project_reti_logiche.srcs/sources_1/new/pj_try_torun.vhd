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
end project_reti_logiche;

architecture Behavioral of project_reti_logiche_fsm_min is

    type state_type is (S_RST, S_IDLE, S_BUSY, S_DONE);
    signal next_state, current_state : state_type;

    signal op            : std_logic_vector(1 downto 0) := (others => '0');
    signal task_id       : std_logic_vector(5 downto 0) := (others => '0');
    signal task_priority : std_logic_vector(1 downto 0) := (others => '0');
    signal out_task_id   : std_logic_vector(5 downto 0) := (others => '0');

    -- n_ciclo: contatore del ciclo corrente dentro S_BUSY.Mi serve xk ogni accesso alla memoria richiede 2 cicli
    

    signal n_cicle       : integer range 0 to 255 := 0;
    signal idx           : integer range 0 to 64  := 1;
    signal task_count    : integer range 0 to 63  := 0;
    signal mem_data_reg  : std_logic_vector(7 downto 0) := (others => '0');
    signal pos_in    : integer range 0 to 64  := 1;

    -- op10_i: i va da 0 a 3 . se è 0 scorro lista , se è 1 faccio shift task , se è 2 inserisco e aggiorno contatore
    signal op10_i : integer range 0 to 2 := 0;

    signal op_done    : std_logic := '0';
    signal op_complete: std_logic;
    signal new_in_sig : std_logic_vector(7 downto 0);

begin

    o_task_id   <= out_task_id;
    op_complete <= op_done;

    delta : process(current_state, op, n_cicle, idx, task_count,
                    mem_data_reg, pos_in, op10_i,
                    task_id, task_priority)
        
    variable priority     : unsigned(1 downto 0);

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

            when S_IDLE =>
                null;

            when S_BUSY =>
                case op is

                  
                    -- OP=00: decrementa priorità (incrementa valore,satura a 3)
                    -- primo ciclo (n_cicle = 0) leggi mem[0]
                    -- secondo ciclo (n_cicle = 1)  task_count valido, leggi mem[1] se count>0
                    -- dal secondo in poi ogni n_cicle = 2n leggi mem[idx]
                    -- dal secondo in poi ogni n_cicle = 2n+1 scrivi mem[idx] con priority aumentata di 1 (fino al max ovv)
                    
                    when "00" =>
                        if n_cicle = 0 then
                            o_mem_en   <= '1';
                            o_mem_addr <= (others => '0');
                        elsif n_cicle = 1 then
                            if task_count > 0 then
                                o_mem_en   <= '1';
                                o_mem_addr <= std_logic_vector(to_unsigned(1, 16)); -- 1 o idx?
                            end if;
                        elsif n_cicle mod 2 = 0 then
                            o_mem_en   <= '1';
                            o_mem_addr <= std_logic_vector(to_unsigned(idx, 16)); -- serve o l'ho già messo nel ciclo sopra?
                        else
                            priority := unsigned(mem_data_reg(1 downto 0));
                            if priority < 3 then priority := priority + 1; 
                               end if;
                                   
                            new_in_sig <= mem_data_reg(7 downto 2) & std_logic_vector(priority);

                            o_mem_en   <= '1';
                            o_mem_we   <= '1';
                            o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));
                            o_mem_data <= new_in_sig;
                        end if;

                   
                    -- OP=01: pop primo task
                    -- n_cicle=0  leggi mem[0]
                    -- n_cicle=1  task_count valido
                    --   se count>0 leggi mem[1]
                    --   se count=0 op_done si alza (in register)
                    -- n_cicle=2 mem[1] valido in i_mem_data:
                    --   salva ID (in register), leggi mem[2] se count≥2
                    -- n_cicle=3..N+1   scrivi mem[idx-1] con mem_data_reg (shift)
                    -- n_cicle=N+2 scrivi nuovo contatore in mem[0]
                    
                    when "01" =>
                        if n_cicle = 0 then
                            o_mem_en   <= '1';
                            o_mem_addr <= (others => '0');
                        elsif n_cicle = 1 then
                            if task_count > 0 then
                                o_mem_en   <= '1';
                                o_mem_addr <= std_logic_vector(to_unsigned(1, 16));
                            end if;
                        elsif n_cicle = 2 then
                            -- mem[1] è valido quindi passo a leggere il secondo indirizzo se il count >= 2
                            if task_count >= 2 then
                                o_mem_en   <= '1';
                                o_mem_addr <= std_logic_vector(to_unsigned(2, 16));
                            end if;
                        elsif n_cicle = task_count + 1 then
                            -- scrivi mem_data_reg (quello prima) in mem[idx-1]
                            o_mem_en   <= '1';
                            o_mem_we   <= '1';
                            o_mem_addr <= std_logic_vector(to_unsigned(idx - 1, 16));
                            o_mem_data <= mem_data_reg;
                        elsif n_cicle = task_count + 2 then
                            o_mem_en   <= '1';
                            o_mem_we   <= '1';
                            o_mem_addr <= (others => '0');
                            if task_count > 0 then
                                o_mem_data <= std_logic_vector(to_unsigned(task_count - 1, 8));
                            else
                                o_mem_data <= (others => '0');
                            end if;
                        end if;

                 
                    -- OP=10: inserimento ordinato
                    -- leggi
                    --   n_cicle=0  leggi mem[0]
                    --   n_cicle=1  task_count valido
                    --   n_cicle pari ≥2 leggi mem[idx]
                    --   n_cicle dispari confronto (in register)
                    -- fai shift(parti da infondo e vai verso pos_in):
                    --   n_cicle pari leggi mem[idx]
                    --   n_cicle dispari scrivi mem[idx+1] con mem_data_reg
                    -- inserisci e aggiorna il count
                    --   n_cicle=0 scrivi task in mem[pos_in]
                    --   n_cicle=1 scrivi nuovo contatore in mem[0]
                    
                    when "10" =>
                        case op10_i is
                            when 0 =>
                                if n_cicle = 0 then
                                    o_mem_en   <= '1';
                                    o_mem_addr <= (others => '0');
                                elsif n_cicle = 1 then
                                    null;
                                elsif n_cicle mod 2 = 0 then
                                    o_mem_en   <= '1';
                                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));
                                else
                                    null;
                                end if;
                            when 1 =>
                                if n_cicle mod 2 = 0 then
                                    o_mem_en   <= '1';
                                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));
                                else
                                    o_mem_en   <= '1';
                                    o_mem_we   <= '1';
                                    o_mem_addr <= std_logic_vector(to_unsigned(idx + 1, 16));
                                    o_mem_data <= mem_data_reg;
                                end if;
                            when 2 =>
                                if n_cicle = 0 then
                                    o_mem_en   <= '1';
                                    o_mem_we   <= '1';
                                    o_mem_addr <= std_logic_vector(to_unsigned(insert_pos, 16));
                                    o_mem_data(7 downto 2) <= task_id ;
                                    o_mem_data(1 downto 0) <= task_priority;
                                        
                                elsif n_cicle = 1 then
                                    o_mem_en   <= '1';
                                    o_mem_we   <= '1';
                                    o_mem_addr <= (others => '0');
                                    o_mem_data <= std_logic_vector(to_unsigned(task_count + 1, 8));
                                end if;
                            when others => null;
                        end case;

                    -- OP=11: svuota la lista e scrivi 0 a mem[0]
                    
                    when "11" =>
                        if n_cicle = 0 then
                            o_mem_en   <= '1';
                            o_mem_we   <= '1';
                            o_mem_addr <= (others => '0');
                            o_mem_data <= (others => '0');
                        end if;

                    when others => null;
                end case;

            when S_DONE =>
                o_done <= '1';

        end case;
    end process;


    lambda : process(current_state, i_start, op_complete)
    begin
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


    -- alzo op_done nel ciclo in cui eseguo ultima azione cosi a quello dopo
    -- lambda vede op_complete='1' e va in S_DONE.

    state_register : process(i_clk, i_rst)
    begin
        if i_rst = '1' then
            current_state  <= S_RST;
            op             <= (others => '0');
            task_id        <= (others => '0');
            task_priority  <= (others => '0');
            out_task_id    <= (others => '0');
            n_cicle          <= 0;
            idx            <= 1;
            task_count     <= 0;
            mem_data_reg   <= (others => '0');
            pos_in     <= 1;
            op10_i  <= 0;
            op_done        <= '0';

        elsif rising_edge(i_clk) then
            current_state <= next_state;
            op_done       <= '0'; -- default: abbassa ogni ciclo

            
            if current_state = S_IDLE and i_start = '1' then
                op            <= i_op;
                task_id       <= i_task_id;
                task_priority <= i_task_priority;
                n_cicle         <= 0;
                idx           <= 1;
                pos_in    <= 1;
                op10_i <= 0;
                out_task_id   <= (others => '0');
            end if;

            if current_state = S_BUSY then
                case op is

                    -- OP=00
                    when "00" =>
                        if n_cicle = 0 then
                            n_cicle <= 1;
                        elsif n_cicle = 1 then
                            -- i_mem_data = mem[0]: salva task_count
                            task_count <= to_integer(unsigned(i_mem_data));
                            if to_integer(unsigned(i_mem_data)) = 0 then
                                op_done <= '1'; -- lista vuota: finito subito
                            else
                                idx   <= 1;
                                n_cicle <= 2;
                            end if;
                        elsif n_cicle mod 2 = 0 then
                            -- ciclo di lettura: salva dato letto
                            mem_data_reg <= i_mem_data;
                            n_cicle        <= n_cicle + 1;
                        else
                            -- ciclo di scrittura: avanza o termina
                            if idx = task_count then
                                op_done <= '1'; -- ultimo task scritto
                            else
                                idx   <= idx + 1;
                                n_cicle <= n_cicle + 1;
                            end if;
                        end if;

                    -- OP=01
                    when "01" =>
                        if n_cicle = 0 then
                            n_cicle <= 1;
                        elsif n_cicle = 1 then
                            -- i_mem_data = mem[0]: salva task_count
                            task_count <= to_integer(unsigned(i_mem_data));
                            if to_integer(unsigned(i_mem_data)) = 0 then
                                op_done <= '1'; -- lista vuota: out_task_id rimane 0
                            else
                                n_cicle <= 2;
                                idx   <= 2;
                            end if;
                        elsif n_cicle = 2 then
                            -- FIX TIMING: i_mem_data = mem[1] valido ora
                            -- salva ID estratto e mem_data_reg per lo shift
                            out_task_id  <= i_mem_data(7 downto 2);
                            mem_data_reg <= i_mem_data;
                            if task_count = 1 then
                                -- 1 solo task: nessuno shift, vai a scrivere count
                                n_cicle <= task_count + 2;
                            else
                                n_cicle <= 3;
                            end if;
                        elsif n_cicle <= task_count + 1 then
                            -- FIX TIMING: i_mem_data = mem[idx] valido ora
                            -- salva che lo scrivi al prox ciclo
                            mem_data_reg <= i_mem_data;
                            idx          <= idx + 1;
                            n_cicle        <= n_cicle + 1;
                        elsif n_cicle = task_count + 2 then
                            -- contatore aggiornato in mem[0]: finito
                            op_done <= '1';
                        end if;

                    -- OP=10
                    when "10" =>
                        case op10_i is

                        
                            when 0 =>
                                if n_cicle = 0 then
                                    n_cicle <= 1;
                                elsif n_cicle = 1 then
                                    -- i_mem_data = mem[0]: salva task_count
                                    task_count <= to_integer(unsigned(i_mem_data));
                                    if to_integer(unsigned(i_mem_data)) = 0 then
                                        -- lista vuota: inserisci in pos 1
                                        pos_in    <= 1;
                                        op10_i    <= 2;
                                        n_cicle   <= 0;
                                    else
                                        idx     <= 1;
                                        n_cicle <= 2;
                                    end if;
                                elsif n_cicle mod 2 = 0 then
                                    -- ciclo di lettura: salva dato
                                    mem_data_reg <= i_mem_data;
                                    n_cicle        <= n_cicle + 1;
                                else
                                    -- confronta priorità task letto con quella da inserire
                                    if unsigned(mem_data_reg(1 downto 0)) > unsigned(task_priority) then
                                        -- trovata posizione: shift dal fondo
                                        pos_in    <= idx;
                                        idx       <= task_count;
                                        op10_i    <= 1;
                                        n_cicle   <= 0;
                                    elsif idx = task_count then
                                        -- fine lista: inserisci in coda
                                        pos_in     <= task_count + 1;
                                        op10_i     <= 2;
                                        n_cicle    <= 0;
                                    else
                                        idx     <= idx + 1;
                                        n_cicle <= n_cicle + 1;
                                    end if;
                                end if;

                           
                            when 1 =>
                                if n_cicle mod 2 = 0 then
                                    -- ciclo di lettura
                                    mem_data_reg   <= i_mem_data;
                                    n_cicle        <= n_cicle + 1;
                                else
                                    -- ciclo di scrittura
                                    if idx = pos_in then
                                        -- shift completato
                                        op10_i    <= 2;
                                        n_cicle   <= 0;
                                    else
                                        idx     <= idx - 1;
                                        n_cicle <= n_cicle + 1;
                                    end if;
                                end if;

                          
                            when 2 =>
                                if n_cicle = 0 then
                                    n_cicle <= 1;
                                elsif n_cicle = 1 then
                                    op_done <= '1'; -- contatore aggiornato: finito
                                end if;

                            when others => null;
                        end case;

                    -- OP=11
                    when "11" =>
                        if n_cicle = 0 then
                            n_cicle   <= 1;
                            op_done <= '1'; -- scrittura mem[0]=0 emessa: finito
                        end if;

                    when others => null;
                end case;
            end if;

        end if;
    end process;

end Behavioral;
