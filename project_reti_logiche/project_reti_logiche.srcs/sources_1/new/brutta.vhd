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

    signal op_complete_reg : std_logic := '0';
    signal step    : unsigned(4 downto 0) := (others => '0');
    signal count   : unsigned(7 downto 0) := (others => '0');
    signal idx     : unsigned(7 downto 0) := (others => '0');
    signal ins_pos : unsigned(7 downto 0) := (others => '0');

begin
    o_task_id <= out_task_id;

    --op_complete <= '1' when current_state = S_BUSY else '0';
    op_complete <= op_complete_reg;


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
            --out_task_id   <= (others => '0');  --gestisco nel datapath
        elsif rising_edge(i_clk) then
            current_state <= next_state;

            if current_state = S_IDLE and i_start = '1' then
                op           <= i_op;
                task_id      <= i_task_id;
                task_priority<= i_task_priority;
            end if;

            --if current_state = S_BUSY and op_complete = '1' then   --gestisco nel datapath
                --case op is
                    --when "01" =>
                        --out_task_id<= task_id;
                    --when others =>
                        --out_task_id<= out_task_id;
                --end case;
            --end if;
        end if;
    end process;


Dentro `S_BUSY` usiamo un contatore `step` per sapere a che punto siamo. Il principio base della memoria sincrona è: **emetti l'indirizzo in un ciclo, il dato è su `i_mem_data` nel ciclo successivo**. Per questo ogni lettura costa due step: uno per chiedere, uno per leggere.

step 0  →  tutti: leggo addr[0]
step 1  →  tutti: ho count, smisto verso i passi dell'operazione
step 2/3   →  OP=00: loop lettura/scrittura priorità incrementata
step 4..8  →  OP=01: leggi primo, shift, aggiorna count
step 10..15 → OP=10: scan priorità, shift a destra, inserisci
step 20    →  OP=11: azzera addr[0]

-- DATAPATH: tiene traccia di step, count, idx, ins_pos, out_task_id e quando terminare (op_complete_reg).

datapath : process(i_clk, i_rst)
begin
    if i_rst = '1' then
        step            <= (others => '0');
        count           <= (others => '0');
        idx             <= (others => '0');
        ins_pos         <= (others => '0');
        out_task_id     <= (others => '0');
        op_complete_reg <= '0';

    elsif rising_edge(i_clk) then

        -- quando parte una nuova operazione, azzero lo stato interno
        if current_state = S_IDLE and i_start = '1' then
            step            <= (others => '0');
            op_complete_reg <= '0';
            out_task_id     <= (others => '0');
        end if;

        if current_state = S_BUSY then
            case to_integer(step) is

                -- step 0: abbiamo appena emesso la lettura di addr[0]
                when 0 =>
                    step <= to_unsigned(1, 5);

                -- step 1: i_mem_data ha il numero di task presenti
                when 1 =>
                    count <= unsigned(i_mem_data);
                    case op is
                        when "00" =>
                            if unsigned(i_mem_data) = 0 then
                                op_complete_reg <= '1';   -- lista vuota, niente da fare
                            else
                                idx  <= to_unsigned(1, 8);
                                step <= to_unsigned(2, 5);
                            end if;

                        when "01" =>
                            if unsigned(i_mem_data) = 0 then
                                out_task_id     <= (others => '0');  -- lista vuota -> ID=0
                                op_complete_reg <= '1';
                            else
                                step <= to_unsigned(4, 5);
                            end if;

                        when "10" =>
                            if unsigned(i_mem_data) = 0 then
                                ins_pos <= to_unsigned(1, 8);  -- lista vuota: inserisco in pos 1
                                step    <= to_unsigned(14, 5);
                            else
                                idx  <= to_unsigned(1, 8);
                                step <= to_unsigned(10, 5);
                            end if;

                        when "11" =>
                            step <= to_unsigned(20, 5);

                        when others => null;
                    end case;

                ---------------------------------------------------------------
                -- OP=00: loop read(idx) / write(idx con priorità++)
                ---------------------------------------------------------------
                when 2 =>   -- lettura addr[idx] in volo
                    step <= to_unsigned(3, 5);

                when 3 =>   -- i_mem_data ha task[idx], mem_ctrl lo riscrive
                    if idx = count then
                        op_complete_reg <= '1';
                    else
                        idx  <= idx + 1;
                        step <= to_unsigned(2, 5);
                    end if;

                ---------------------------------------------------------------
                -- OP=01: leggi il primo, shifta tutto, aggiorna count
                ---------------------------------------------------------------
                when 4 =>   -- lettura addr[1] in volo
                    step <= to_unsigned(5, 5);

                when 5 =>   -- i_mem_data ha task[1]: salvo l'ID da restituire
                    out_task_id <= i_mem_data(7 downto 2);
                    idx         <= to_unsigned(1, 8);
                    if count = 1 then
                        step <= to_unsigned(8, 5);   -- solo un elemento: niente shift
                    else
                        step <= to_unsigned(6, 5);
                    end if;

                when 6 =>   -- lettura addr[idx+1] in volo
                    step <= to_unsigned(7, 5);

                when 7 =>   -- i_mem_data ha task[idx+1], mem_ctrl lo copia in addr[idx]
                    if idx = count - 1 then
                        step <= to_unsigned(8, 5);
                    else
                        idx  <= idx + 1;
                        step <= to_unsigned(6, 5);
                    end if;

                when 8 =>   -- mem_ctrl scrive count-1 in addr[0], siamo finiti
                    op_complete_reg <= '1';

                ---------------------------------------------------------------
                -- OP=10: scan per trovare la posizione, shift a destra, inserisci
                ---------------------------------------------------------------
                when 10 =>  -- lettura addr[idx] in volo (fase scan)
                    step <= to_unsigned(11, 5);

                when 11 =>  -- i_mem_data ha task[idx]: confronto priorità
                    if unsigned(i_mem_data(1 downto 0)) > unsigned(task_priority) then
                        -- trovata la posizione: il nuovo task va prima di questo
                        ins_pos <= idx;
                        idx     <= count;   -- lo shift parte dal fondo
                        step    <= to_unsigned(12, 5);
                    elsif idx = count then
                        -- non trovato: appendo in fondo
                        ins_pos <= count + 1;
                        step    <= to_unsigned(14, 5);
                    else
                        idx  <= idx + 1;
                        step <= to_unsigned(10, 5);
                    end if;

                when 12 =>  -- lettura addr[idx] in volo (fase shift)
                    step <= to_unsigned(13, 5);

                when 13 =>  -- i_mem_data ha task[idx], mem_ctrl lo sposta in addr[idx+1]
                    if idx = ins_pos then
                        step <= to_unsigned(14, 5);
                    else
                        idx  <= idx - 1;
                        step <= to_unsigned(12, 5);
                    end if;

                when 14 =>  -- mem_ctrl inserisce il nuovo task in addr[ins_pos]
                    step <= to_unsigned(15, 5);

                when 15 =>  -- mem_ctrl aggiorna count, finito
                    op_complete_reg <= '1';

                ---------------------------------------------------------------
                -- OP=11: azzera addr[0]
                ---------------------------------------------------------------
                when 20 =>
                    op_complete_reg <= '1';

                when others => null;
            end case;
        end if;

        -- quando la logica esterna toglie START, ci prepariamo per il giro dopo
        if current_state = S_DONE and i_start = '0' then
            op_complete_reg <= '0';
            step            <= (others => '0');
        end if;

    end if;
end process;

---------------------------------------------------------------------------
-- MEM_CTRL: gestione combinatoria dei pin di memoria.
-- Regola fondamentale: se allo step N emetto un addr in lettura,
-- i_mem_data è valido allo step N+1 (memoria sincrona = 1 ciclo di latenza).
-- Quindi ogni coppia (leggi/usa) occupa due step consecutivi.
---------------------------------------------------------------------------
mem_ctrl : process(current_state, step, idx, ins_pos, count,
                   i_mem_data, task_id, task_priority)
begin
    o_mem_en   <= '0';
    o_mem_we   <= '0';
    o_mem_addr <= (others => '0');
    o_mem_data <= (others => '0');

    case current_state is

        -- al reset azziamo subito addr[0]
        when S_RST =>
            o_mem_en   <= '1';
            o_mem_we   <= '1';
            o_mem_addr <= (others => '0');
            o_mem_data <= (others => '0');

        when S_BUSY =>
            case to_integer(step) is

                -- tutti: leggo addr[0] per sapere quanti task ci sono
                when 0 =>
                    o_mem_en   <= '1';
                    o_mem_addr <= (others => '0');

                -- OP=00: emetto lettura di task[idx]
                when 2 =>
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(resize(idx, 16));

                -- OP=00: i_mem_data è task[idx]; riscrivo con priorità+1 (satura a 3)
                when 3 =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(resize(idx, 16));
                    if unsigned(i_mem_data(1 downto 0)) < 3 then
                        o_mem_data <= i_mem_data(7 downto 2) &
                                      std_logic_vector(unsigned(i_mem_data(1 downto 0)) + 1);
                    else
                        o_mem_data <= i_mem_data;   -- già a 3, non tocco niente
                    end if;

                -- OP=01: leggo il primo task (addr[1])
                when 4 =>
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(to_unsigned(1, 16));

                -- OP=01: leggo addr[idx+1] per spostarlo indietro
                when 6 =>
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(resize(idx + 1, 16));

                -- OP=01: i_mem_data è task[idx+1]; lo copio in addr[idx]
                when 7 =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(resize(idx, 16));
                    o_mem_data <= i_mem_data;

                -- OP=01: scrivo il nuovo numero di task in addr[0]
                when 8 =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');
                    o_mem_data <= std_logic_vector(count - 1);

                -- OP=10 scan: leggo addr[idx] per confrontare la priorità
                when 10 =>
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(resize(idx, 16));

                -- OP=10 shift: leggo addr[idx] per spostarlo a destra
                when 12 =>
                    o_mem_en   <= '1';
                    o_mem_addr <= std_logic_vector(resize(idx, 16));

                -- OP=10 shift: i_mem_data è task[idx]; lo copio in addr[idx+1]
                when 13 =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(resize(idx + 1, 16));
                    o_mem_data <= i_mem_data;

                -- OP=10 insert: scrivo il nuovo task nella posizione trovata
                when 14 =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= std_logic_vector(resize(ins_pos, 16));
                    o_mem_data <= task_id & task_priority;

                -- OP=10: aggiorno il contatore
                when 15 =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');
                    o_mem_data <= std_logic_vector(count + 1);

                -- OP=11: azzero addr[0]
                when 20 =>
                    o_mem_en   <= '1';
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');
                    o_mem_data <= (others => '0');

                when others => null;
            end case;

        when others => null;
    end case;
end process;


end behavioural;
