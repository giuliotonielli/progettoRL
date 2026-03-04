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

    type state_type is (S_RST, S_IDLE, S_BUSY, S_DONE);
    signal next_state, current_state : state_type;

    signal op            : std_logic_vector(1 downto 0) := (others => '0');
    signal task_id       : std_logic_vector(5 downto 0) := (others => '0');
    signal task_priority : std_logic_vector(1 downto 0) := (others => '0');
    signal out_task_id   : std_logic_vector(5 downto 0) := (others => '0');

    signal n_cicle       : integer range 0 to 255 := 0;
    signal idx           : integer range 0 to 64  := 1;
    signal task_count    : integer range 0 to 63  := 0;
    signal mem_data_reg  : std_logic_vector(7 downto 0) := (others => '0');
    signal pos_in        : integer range 0 to 64  := 1;
    signal op10_i        : integer range 0 to 2   := 0;
    signal op_done       : std_logic := '0';

begin

    o_task_id <= out_task_id;


    delta : process(current_state, op, n_cicle, idx, task_count,
                    mem_data_reg, pos_in, op10_i, task_id, task_priority)
        variable priority_v : unsigned(1 downto 0);
        variable new_task_v : std_logic_vector(7 downto 0);
    begin                                                         -inizializzo il tutto
        priority_v := (others => '0');
        new_task_v := (others => '0');
        o_done     <= '0';
        o_mem_en   <= '0';
        o_mem_we   <= '0';
        o_mem_addr <= (others => '0');
        o_mem_data <= (others => '0');

        case current_state is

           
            when S_RST =>             --se sono nel primo stato
                if n_cicle = 0 then   --se sono al primo ciclo
                    o_mem_en   <= '1';       --abilito lettura e scrittura
                    o_mem_we   <= '1';
                    o_mem_addr <= (others => '0');   --indirizzo 0
                    o_mem_data <= (others => '0');   -- dati 0
                else
                    o_done <= '1';              --se non sono al primo ciclo metto done a 1(ho fatto)
                end if;

            when S_IDLE => null;             --se sono in s_idle non faccio niente

            when S_BUSY =>                   --se sono in s_busy (stato operativo) faccio cose
                case op is

                    -- OP=00
                    -- Ciclo 0        : leggi mem[0]
                    -- Ciclo 1        : task_count valido; leggi mem[1] se count>0
                    -- Ciclo 2k (k≥1) : leggi mem[idx]
                    -- Ciclo 2k+1     : scrivi mem[idx] con priorità+1 (saturata a 3)
                    when "00" =>
                        if n_cicle = 0 then    --se sono al primo ciclo . Per aggiornamento in un altro pezzo del codice (x non scrivere "come in C") 
                            o_mem_en   <= '1';   -- abilito lettura
                            o_mem_addr <= (others => '0');   --leggo quello che c'è all'indirizzo 0
                        elsif n_cicle = 1 then      --se sono al secondo ciclo
                            if task_count > 0 then    -- se task count(quello che ho letto all'indirizzo 0) è maggiore di zero 
                                o_mem_en   <= '1';     -- abilito lettura
                                o_mem_addr <= std_logic_vector(to_unsigned(1, 16));   --metto contenuto della prima cella(cella n.1 che continene il primo task)
                            end if;
                        elsif n_cicle mod 2 = 0 then    --se sono al ciclo 2(ma da 2 in poi ogni volta che è pari) .(potrei aggiungere for su idx ma sarebbe da C vedo di gestire d'altra parte)
                            o_mem_en   <= '1';                                            --abilito lettura
                            o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));         --metto al posto dell'indirizzo quello che c'è nella cella idx
                        else
                            priority_v := unsigned(mem_data_reg(1 downto 0));       --altrimenti da ciclo 3 (ogni volta che è dispari) . metto al posto di variabile priority quella della cella
                            if priority_v < 3 then priority_v := priority_v + 1;     --se è minore di 3 aggiungo 1 alla variabile (decremento priorita) SEGNALO POSSIBILE CASO TEST PRIORITY>3
                               end if;
                            new_task_v <= mem_data_reg(7 downto 2) & std_logic_vector(priority_v);  --scrivo la variabile con il vecchio ID e la nuova priority
                            o_mem_en   <= '1';                                                       --abilito lettura scrittura prendo indirizzo e vado a riscrivere la cella
                            o_mem_we   <= '1';
                            o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));           --prendo indirizzo 
                            o_mem_data <= new_task_v;                                       --salvo dato nuovo 

                        end if;

                    -- OP=01
                    -- Ciclo 0        : leggi mem[0]
                    -- Ciclo 1        : task_count valido; leggi mem[1] se count>0
                    -- Ciclo 2        : mem[1] valido -> salva out_task_id
                    --                  leggi mem[2] se task_count>=2
                    -- Ciclo 2k (k≥2) : leggi mem[idx]   (idx=k)
                    -- Ciclo 2k+1     : scrivi mem[idx-1] con mem_data_reg
                    -- Ciclo 2*tc+1   : scrivi mem[tc-1] con mem_data_reg (ultimo shift)
                    --   [solo se task_count>=2; se task_count=1 questo ciclo non esiste]
                    -- Ciclo finale   : scrivi mem[0] = task_count-1
                    --
                    -- NOTA: i cicli shift sono alternati lettura/scrittura come OP=00.
                    --   idx parte da 2 e avanza di 1 ad ogni coppia di cicli.
                    --   La coppia k-esima (k da 1 a task_count-1):
                    --     ciclo pari  legge  mem[idx]   con idx=k+1
                    --     ciclo disp  scrive mem[idx-1] con mem_data_reg (=mem[idx] del ciclo prec)
                    when "01" =>
                        if n_cicle = 0 then    --se sono al primo ciclo 
                            o_mem_en   <= '1';   -- abilito lettura
                            o_mem_addr <= (others => '0');   -- leggo ciò che c'è alla cella di indirizzo 0(il task_count)
                        elsif n_cicle = 1 then --se sono al secondo ciclo
                            --task_count <= mem_data_reg; capisci se puoi metterlo altrove
                            if task_count > 0 then     -- se il task_count è maggiore di 0
                                o_mem_en   <= '1';                                    --abilito lettura e leggo ciò che c'è alla cella 1 cioè il primo task
                                o_mem_addr <= std_logic_vector(to_unsigned(1, 16));
                            end if;
                        elsif n_cicle = 2 then  -- se sono al terzo ciclo  vuol dire che la prima cella è ok
                            --o_task_id  <= i_mem_data(7 downto 2);  -- metto al task out quello che c'era nella prima cella(letta al ciclo precedente xk se mem sincrona ricevo in questo ciclo)
                            if task_count >= 2 then-- se ho almeno 2 task 
                                o_mem_en   <= '1';          --abilito lettura
                                o_mem_addr <= std_logic_vector(to_unsigned(2, 16));  --leggo ciò che c'è all'indirizzo 2
                            end if;
                        elsif n_cicle mod 2 = 0 then  -- se sono ad un ciclo pari abilito lettura leggo cella ad idx(capire aggiornamento idx)
                            o_mem_en   <= '1';
                            o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));  --qua leggo ciò che ho all'indirizzo 
                        elsif n_cicle mod 2 = 1 and n_cicle >= 3 then  -- se sono ad un ciclo dispari e maggiore o uguale a 3 abilito lettura e scrittura 
                            o_mem_en   <= '1';   
                            o_mem_we   <= '1';
                            o_mem_addr <= std_logic_vector(to_unsigned(idx - 1, 16));  --leggo quello che c'è all'indice precedente
                            o_mem_data <= mem_data_reg;                              --salvo quello che ho letto al ciclo precedente , cioè indirizzo idx
                        end if;
                        -- la scrittura del contatore avviene nel ciclo "finale" gestito
                        -- dal register che emette direttamente tramite segnali dedicati:
                        -- vedere commento nel register per il ciclo di chiusura

                    -- OP=10 fase 0: scansione
                    -- OP=10 fase 1: shift destra (cicli alternati lettura/scrittura)
                    --   n_cicle=0  primo ciclo: emetti solo lettura mem[idx], nessuna lettura i_mem_data
                    --   n_cicle=1  i_mem_data valido -> salva mem_data_reg; emetti scrittura mem[idx+1]
                    --   n_cicle=2  emetti lettura mem[idx-1]
                    --   n_cicle=3  i_mem_data valido -> salva mem_data_reg; emetti scrittura mem[idx]
                    --   ...
                    -- OP=10 fase 2: scrivi task in mem[pos_in], poi aggiorna mem[0]
                    when "10" =>
                        case op10_i is
                            when 0 =>
                                if n_cicle = 0 then  --se sono al primo ciclo abilito lettura e leggo quello che ho all'indirizzo 0 (il task_count)
                                    o_mem_en   <= '1';
                                    o_mem_addr <= (others => '0');
                                elsif n_cicle = 1 then --se sono al secondo ciclo non faccio niente
                                    null;
                                elsif n_cicle mod 2 = 0 then --se sono a cicli pari maggiori o uguali a n_cicle 2 abilito lettura e leggo la cella
                                    o_mem_en   <= '1';
                                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));
                                else                          --a quelli dispari non faccio niente
                                    null;
                                end if;

                            when 1 =>
                                -- n_cicle=0: emetti prima lettura, i_mem_data non ancora valido
                                -- n_cicle=1,3,5,...: scrivi mem[idx+1] con mem_data_reg
                                -- n_cicle=2,4,6,...: leggi mem[idx] (idx già decrementato)
                                if n_cicle = 0 then --primo ciclo abilito lettura e leggo
                                    o_mem_en   <= '1';
                                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));
                                elsif n_cicle mod 2 = 1 then  --cicli dispari abilito lettura e scrittura e leggo quello dopo salvandomi il dato di quello letto prima
                                    o_mem_en   <= '1';
                                    o_mem_we   <= '1';
                                    o_mem_addr <= std_logic_vector(to_unsigned(idx + 1, 16));
                                    o_mem_data <= mem_data_reg;
                                else                          -- cicli pari abilito lettura della cella idx della memoria (idx lo gestisco sotto nel register)
                                    o_mem_en   <= '1';
                                    o_mem_addr <= std_logic_vector(to_unsigned(idx, 16));
                                end if;

                            when 2 =>
                                if n_cicle = 0 then  --se sono al primo ciclo abilito lettura e scrittura 
                                    o_mem_en              <= '1';
                                    o_mem_we              <= '1';
                                    o_mem_addr            <= std_logic_vector(to_unsigned(pos_in, 16));  --la memoria deve guardare la cella all'indirizzo pos_in
                                    o_mem_data(7 downto 2) <= task_id;                   --scrivi il dato alla posizione pos in con relativi id e priority
                                    o_mem_data(1 downto 0) <= task_priority;
                                elsif n_cicle = 1 then  --se sono al secondo ciclo abilito lettura e scrittura 
                                    o_mem_en   <= '1';
                                    o_mem_we   <= '1';
                                    o_mem_addr <= (others => '0'); --memoria guarda indirizzo 0
                                    o_mem_data <= std_logic_vector(to_unsigned(task_count + 1, 8));  --aggiorna task_count(+1)
                                end if;

                            when others => null;
                        end case;

            
                    when "11" =>
                        if n_cicle = 0 then  --se sono al primo ciclo abilito lettura e scrittura accedo indirizzo 0 e metto tutto a 0 
                            o_mem_en   <= '1';
                            o_mem_we   <= '1';
                            o_mem_addr <= (others => '0');
                            o_mem_data <= (others => '0');
                        end if;  --POSSO AGGIUNGERE CHE METTO TUTTI GLI ALTRI INDIRIZZI A ZERO (non è obbligatorio)

                    when others => null;
                end case;

            when S_DONE =>
                o_done <= '1';

        end case;
    end process;

          
    lambda : process(current_state, i_start, op_done, n_cicle)
    begin
        next_state <= current_state;
        case current_state is
            when S_RST =>
                if n_cicle = 1 then   --se sono al secondo ciclo(n_cicle parte da 0) vado al prossimo stato xk ho finito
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


          
    state_register : process(i_clk, i_rst)
    begin
        if i_rst = '1' then
            current_state <= S_RST;
            op            <= (others => '0');
            task_id       <= (others => '0');
            task_priority <= (others => '0');
            out_task_id   <= (others => '0');
            n_cicle       <= 0;
            idx           <= 1;
            task_count    <= 0;
            mem_data_reg  <= (others => '0');
            pos_in        <= 1;
            op10_i        <= 0;
            op_done       <= '0';

        elsif rising_edge(i_clk) then
            current_state <= next_state;
            op_done       <= '0';

            -- Avanzamento S_RST
            if current_state = S_RST then
                if n_cicle = 0 then
                    n_cicle <= 1;
                end if;
            end if;

            -- Campiona ingressi all'avvio
            if current_state = S_IDLE and i_start = '1' then
                op            <= i_op;
                task_id       <= i_task_id;
                task_priority <= i_task_priority;
                n_cicle       <= 0;
                idx           <= 1;
                pos_in        <= 1;
                op10_i        <= 0;
                out_task_id   <= (others => '0');
            end if;

            if current_state = S_BUSY then
                case op is

                    -- OP=00
                    when "00" =>
                        if n_cicle = 0 then
                            n_cicle <= 1;
                        elsif n_cicle = 1 then
                            task_count <= to_integer(unsigned(i_mem_data));
                            if to_integer(unsigned(i_mem_data)) = 0 then
                                op_done <= '1';
                            else
                                idx     <= 1;
                                n_cicle <= 2;
                            end if;
                        elsif n_cicle mod 2 = 0 then
                            mem_data_reg <= i_mem_data;
                            n_cicle      <= n_cicle + 1;
                        else
                            if idx = task_count then
                                op_done <= '1';
                            else
                                idx     <= idx + 1;          --aggiornamento idx
                                n_cicle <= n_cicle + 1;      --aggiornamento n_cicle
                            end if;
                        end if;

                    -- OP=01
                    -- Struttura cicli shift (cicli alternati):
                    --   Ciclo 2 : salva mem[1] in out_task_id e mem_data_reg
                    --             il delta ha già emesso lettura mem[2]
                    --   Ciclo 3 (dispari): i_mem_data=mem[2] -> scrivi mem[1]=mem_data_reg(mem[1])
                    --             salva i_mem_data in mem_data_reg
                    --             emetti lettura mem[3] (nel delta al ciclo 4 pari)
                    --   Ciclo 4 (pari): i_mem_data=mem[3] -> il delta emette lettura mem[3]
                    --             ma aspetta: al ciclo pari il delta emette la LETTURA,
                    --             quindi al ciclo 4 leggiamo mem[3], al ciclo 5 scriviamo mem[2]
                    --
                    -- SCHEMA CORRETTO per tc task (tc>=2):
                    --   n=2: salva mem[1]; delta legge mem[2]
                    --   n=3: salva mem[2] in mem_data_reg; delta scrive mem[1] con vecchio mem_data_reg(=mem[1])?
                    --
                    -- RISCRITTURA COMPLETA con schema pari=leggi / dispari=scrivi:
                    --   n=2 (pari):  delta legge mem[2]; register salva mem[1]->mem_data_reg, salva out_task_id
                    --   n=3 (disp):  delta scrive mem[1] con mem_data_reg(=mem[1])... SBAGLIATO
                    --                vogliamo scrivere mem[1]=mem[2]
                    --
                    -- Il problema è che al ciclo 2 salviamo mem[1] in mem_data_reg
                    -- ma vogliamo copiare mem[2]->mem[1], mem[3]->mem[2] ecc.
                    -- Quindi al ciclo dispari dobbiamo usare i_mem_data (appena letto),
                    -- non mem_data_reg (che contiene il dato del ciclo precedente).
                    --
                    -- SCHEMA FINALE corretto:
                    --   n=2 (pari):  delta legge mem[2]; register salva out_task_id da i_mem_data(=mem[1])
                    --   n=3 (disp):  i_mem_data=mem[2]; delta scrive mem[1]=i_mem_data; delta legge mem[3]
                    --                register salva mem_data_reg=i_mem_data (per eventuale uso futuro)
                    --   n=4 (pari):  i_mem_data=mem[3] -> delta scrive mem[2]=i_mem_data; delta legge mem[4]
                    --   ...
                    --
                    -- CONCLUSIONE: per OP=01 ogni ciclo >= 3 fa contemporaneamente
                    --   scrittura di mem[n_cicle-2] con i_mem_data del ciclo corrente
                    --   lettura di mem[n_cicle] per il ciclo successivo
                    -- Non servono cicli alternati: UN ciclo = una lettura + una scrittura
                    -- (indirizzi diversi, una porta read e una write -> OK per memoria sincrona
                    --  con porte separate o per architetture che supportano read+write simultanei)
                    --
                    -- SE la memoria ha UNA SOLA PORTA (no simultaneous read+write):
                    --   usare schema alternato: ciclo pari=leggi, ciclo dispari=scrivi
                    --   con mem_data_reg come buffer.
                    --
                    -- Implementazione con schema alternato (una porta):
                    --   n=2: i_mem_data=mem[1]; salva out_task_id; delta legge mem[2]
                    --   n=3: i_mem_data=mem[2]; salva in mem_data_reg; (nessuna emit, o emetti scrittura?)
                    --        -> al ciclo 3 abbiamo mem[2] in i_mem_data.
                    --           vogliamo scrivere mem[1]=mem[2].
                    --           quindi al ciclo 3 (dispari) scrivi mem[1] con i_mem_data.
                    --           MA il delta al ciclo dispari usa mem_data_reg, non i_mem_data!
                    --           Soluzione: il register aggiorna mem_data_reg <- i_mem_data
                    --           PRIMA che il delta lo usi... impossibile nello stesso ciclo
                    --           (i segnali VHDL si aggiornano a fine ciclo).
                    --
                    -- SOLUZIONE DEFINITIVA: usare schema:
                    --   n=2 (pari):  leggi mem[2]; salva out_task_id da i_mem_data(=mem[1])
                    --                mem_data_reg <- i_mem_data (=mem[1], non serve per shift)
                    --   n=3 (disp):  i_mem_data=mem[2]; scrivi mem[1] con i_mem_data direttamente
                    --                nel delta (non tramite mem_data_reg!); salva mem_data_reg=i_mem_data
                    --   n=4 (pari):  leggi mem[3]
                    --   n=5 (disp):  scrivi mem[2] con i_mem_data(=mem[3]) ... no, i_mem_data al ciclo 5
                    --                è già mem[3]? No: al ciclo 4 (pari) ho emesso lettura mem[3],
                    --                quindi al ciclo 5 i_mem_data = mem[3]. Corretto.
                    --
                    -- SCHEMA DEFINITIVO OP=01 (una porta, cicli alternati):
                    --   ciclo pari  >= 2: emetti lettura mem[ciclo/2 + 1]  (o meg: mem[idx])
                    --   ciclo dispari >= 3: scrivi mem[(ciclo-1)/2] con i_mem_data corrente
                    --   idx usato per tracciare posizione corrente
                    --
                    -- Semplificando con n_cicle e idx:
                    --   n=2, idx=2: leggi mem[2]
                    --   n=3, idx=2: scrivi mem[1] con i_mem_data; idx->3; n->4
                    --   n=4, idx=3: leggi mem[3]
                    --   n=5, idx=3: scrivi mem[2] con i_mem_data; idx->4; n->6
                    --   ...
                    --   n=2*tc-2, idx=tc: leggi mem[tc]
                    --   n=2*tc-1, idx=tc: scrivi mem[tc-1] con i_mem_data; fine shift
                    --   n=2*tc:           scrivi mem[0] = task_count-1
                    when "01" =>
                        if n_cicle = 0 then
                            n_cicle <= 1;
                        elsif n_cicle = 1 then
                            task_count <= to_integer(unsigned(i_mem_data));
                            if to_integer(unsigned(i_mem_data)) = 0 then
                                op_done <= '1';
                            else
                                n_cicle <= 2;
                                idx     <= 2;
                            end if;
                        elsif n_cicle = 2 then
                            -- i_mem_data = mem[1]: salva out_task_id
                            out_task_id <= i_mem_data(7 downto 2);
                            if task_count = 1 then
                                -- nessuno shift: vai a scrivere contatore
                                n_cicle <= 2 * task_count;
                            else
                                n_cicle <= 3;
                            end if;
                        elsif n_cicle mod 2 = 1 and n_cicle >= 3 then
                            -- ciclo dispari: i_mem_data = mem[idx] appena letto
                            -- il delta scrive mem[idx-1] con i_mem_data
                            -- register: avanza idx e n_cicle
                            if idx = task_count then
                                -- ultimo shift fatto: vai a scrivere contatore
                                n_cicle <= 2 * task_count;
                            else
                                idx     <= idx + 1;
                                n_cicle <= n_cicle + 1;
                            end if;
                        elsif n_cicle mod 2 = 0 and n_cicle >= 4 then
                            -- ciclo pari: lettura mem[idx] emessa nel delta
                            -- nessuna azione nel register tranne avanzare
                            n_cicle <= n_cicle + 1;
                        elsif n_cicle = 2 * task_count then
                            -- scrivi contatore (emesso nel delta)
                            op_done <= '1';
                        end if;

                    -- OP=10
                    when "10" =>
                        case op10_i is
                            when 0 =>
                                if n_cicle = 0 then
                                    n_cicle <= 1;
                                elsif n_cicle = 1 then
                                    task_count <= to_integer(unsigned(i_mem_data));
                                    if to_integer(unsigned(i_mem_data)) = 0 then
                                        pos_in  <= 1;
                                        op10_i  <= 2;
                                        n_cicle <= 0;
                                    else
                                        idx     <= 1;
                                        n_cicle <= 2;
                                    end if;
                                elsif n_cicle mod 2 = 0 then
                                    mem_data_reg <= i_mem_data;
                                    n_cicle      <= n_cicle + 1;
                                else
                                    if unsigned(mem_data_reg(1 downto 0)) > unsigned(task_priority) then
                                        pos_in  <= idx;
                                        idx     <= task_count;
                                        op10_i  <= 1;
                                        n_cicle <= 0;
                                    elsif idx = task_count then
                                        pos_in  <= task_count + 1;
                                        op10_i  <= 2;
                                        n_cicle <= 0;
                                    else
                                        idx     <= idx + 1;
                                        n_cicle <= n_cicle + 1;
                                    end if;
                                end if;

                            when 1 =>
                                -- n=0: emetti lettura mem[idx]; i_mem_data non valido
                                -- n=1: i_mem_data=mem[idx] valido; salva mem_data_reg;
                                --      il delta emette scrittura mem[idx+1]
                                --      se idx>pos_in: decrementa idx, n->2
                                --      se idx=pos_in: shift done, vai a fase 2
                                -- n=2: emetti lettura mem[idx] (idx decrementato)
                                -- n=3: i_mem_data=mem[idx] valido; salva; scrivi mem[idx+1]
                                -- ...
                                if n_cicle = 0 then
                                    -- prima lettura: solo emetti, non leggere i_mem_data
                                    n_cicle <= 1;
                                elsif n_cicle mod 2 = 1 then
                                    -- ciclo dispari: i_mem_data valido; salva; scrivi emessa nel delta
                                    mem_data_reg <= i_mem_data;
                                    if idx = pos_in then
                                        op10_i  <= 2;
                                        n_cicle <= 0;
                                    else
                                        idx     <= idx - 1;
                                        n_cicle <= n_cicle + 1;
                                    end if;
                                else
                                    -- ciclo pari >= 2: lettura emessa nel delta; avanza
                                    n_cicle <= n_cicle + 1;
                                end if;

                            when 2 =>
                                if n_cicle = 0 then
                                    n_cicle <= 1;
                                elsif n_cicle = 1 then
                                    op_done <= '1';
                                end if;

                            when others => null;
                        end case;

                    -- OP=11
                    when "11" =>
                        if n_cicle = 0 then
                            n_cicle <= 1;
                        elsif n_cicle = 1 then
                            op_done <= '1';
                        end if;

                    when others => null;
                end case;
            end if;
        end if;
    end process;

end Behavioral;
