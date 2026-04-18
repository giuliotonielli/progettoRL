library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Questo blocco contiene il controller (FSM) che coordina l'operazione richiesta e guida un datapath separato che si occupa di gestire registri e interfaccia RAM.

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
	
	-- Componente datapath. Esegue le operazioni su RAM e registri,mentre il controller decide la sequenza degli stati.
	
	component datapath is
	
		port (
			i_clk               : in std_logic;
			i_rst               : in std_logic;
			i_start             : in std_logic;
			i_task_id           : in std_logic_vector(5 downto 0);
			i_task_priority     : in std_logic_vector(1 downto 0);
			i_op                : in std_logic_vector(1 downto 0);
			i_state_code        : in integer range 0 to 31;
			i_mem_data          : in std_logic_vector(7 downto 0);
			o_task_id           : out std_logic_vector(5 downto 0);
			o_mem_addr          : out std_logic_vector(15 downto 0);
			o_mem_data          : out std_logic_vector(7 downto 0);
			o_mem_we            : out std_logic;
			o_mem_en            : out std_logic;
			o_op_reg            : out std_logic_vector(1 downto 0);
			o_task_id_reg       : out std_logic_vector(5 downto 0);
			o_task_priority_reg : out std_logic_vector(1 downto 0);
			o_task_count_reg    : out unsigned(5 downto 0);
			o_index_reg         : out unsigned(5 downto 0);
			o_insert_pos_reg    : out unsigned(5 downto 0)
			
		);
	
	end component;         

	-- Elenco degli stati della FSM del controller.Dividiamo le operazioni in passi read/hold/write per allinearsi alla RAM sincrona e 
	-- mantenere il comportamento deterministico
	
	type STATE_TYPE is (
		
		RESET,             -- Stato di reset.Qui inizializziamo la lista come vuota.
		IDLE,              -- Stato di attesa.Si aspetta START=1 per iniziare un'operazione.
		READ_COUNT,        -- Richiede la lettura della cella 0 della RAM, cioè del numero di task(count).
		HOLD_COUNT,        -- Usa il count letto per scegliere il ramo operativo (OP).

		INC_READ,          -- Legge il task corrente durante OP=00 (incremento priorità senza modifica ordine lista).
		INC_HOLD,          -- Campiona il dato letto in INC_READ nel registro interno.
		INC_WRITE,         -- Riscrive il task con priorità incrementata (saturata a 3).

		REMOVE_HEAD_READ,  -- Legge il primo task (RAM(1)) per OP=01.
		REMOVE_HEAD_HOLD,  -- Acquisisce ID letto e decide se avviare lo shift.
		REMOVE_SHIFT_READ, -- Legge l'elemento successivo da spostare a sinistra.
		REMOVE_SHIFT_HOLD, -- Campiona l'elemento letto per la scrittura.
		REMOVE_SHIFT_WRITE,-- Scrive l'elemento nella posizione precedente (shift left).

		INSERT_SCAN_READ,  -- Legge un task durante la scansione per OP=10.
		INSERT_SCAN_HOLD,  -- Confronta le priorità e determina la posizione di inserimento del task.
		INSERT_SHIFT_READ, -- Legge l'elemento da spostare a destra per far spazio.
		INSERT_SHIFT_HOLD, -- Campiona l'elemento da spostare durante lo shift right.
		INSERT_SHIFT_WRITE,-- Scrive l'elemento più a destra di una posizione.
		INSERT_WRITE_NEW,  -- Scrive il nuovo task nella posizione di inserimento trovata.
		
		WRITE_COUNT,       -- Aggiorna RAM(0) con il nuovo numero di task(nuovo count).
		COMPLETE,          -- Stato intermedio di chiusura prima di alzare DONE.
		DONE               -- Operazione terminata: DONE=1 finché START non torna a 0(da specifica).
		
	);       

	signal current_state, next_state : STATE_TYPE := RESET;       
	signal state_code   : integer range 0 to 31 := 0;
  
	signal dp_op_reg       : std_logic_vector(1 downto 0);        
	signal dp_task_id_reg  : std_logic_vector(5 downto 0);      
	signal dp_task_priority_reg : std_logic_vector(1 downto 0);     
	signal dp_task_cdp_task_priority_regount_reg   : unsigned(5 downto 0);    
	signal dp_index_reg  : unsigned(5 downto 0);      
	signal dp_insert_pos_reg  : unsigned(5 downto 0);     

begin       
	
	-- istanza del datapath collegata al controller(FSM) 
	
	DATAPATH0 : datapath
		
		port map (
			i_clk               => i_clk,
			i_rst               => i_rst,
			i_start             => i_start,
			i_task_id           => i_task_id,
			i_task_priority     => i_task_priority,
			i_op                => i_op,
			i_state_code        => state_code,
			i_mem_data          => i_mem_data,
			o_task_id           => o_task_id,
			o_mem_addr          => o_mem_addr,
			o_mem_data          => o_mem_data,
			o_mem_we            => o_mem_we,
			o_mem_en            => o_mem_en,
			o_op_reg            => dp_op_reg,
			o_task_id_reg       => dp_task_id_reg,
			o_task_priority_reg => dp_task_priority_reg,
			o_task_count_reg    => dp_task_count_reg,
			o_index_reg         => dp_index_reg,
			o_insert_pos_reg    => dp_insert_pos_reg
			
		);       

	-- registro di stato.con un reset asincrono la FSM torna in RESET, senza invece, procede verso lo stato successivo sul fronte di salita
		
	process(i_clk, i_rst) 
		
	begin
		if i_rst = '1' then
			current_state <= RESET;
		elsif rising_edge(i_clk) then
			current_state <= next_state;
		end if;
			
	end process;        

	process(current_state, i_start, dp_op_reg, dp_task_id_reg, dp_task_priority_reg, dp_task_count_reg, dp_index_reg, dp_insert_pos_reg, i_mem_data)
			
		variable mem_count : unsigned(5 downto 0);
		
	begin                

		-- Decodifico il count letto in RAM(0) .Leggo 8 bit, ma count max = 63(ne servono 6),quindi i 2 bit più alti devono sempre essere a 00, se non lo sono li impongo tali per 
		-- saturare a 63 che è appunto il MAX count.
		
		mem_count := unsigned(i_mem_data(5 downto 0));  

		if i_mem_data(7 downto 6) /= "00" then
			
			mem_count := to_unsigned(63, 6);

		end if;

		-- per default se non ho transizioni rimango nel current.se ho transizione invece il prossimo stato viene deciso dai vari case dello switch case
		

		next_state <= current_state;          

		case current_state is           
			
			when RESET =>           --se sono in RESET il prossimo stato è IDLE dove attendo START
				next_state <= IDLE;         

			
			when IDLE =>     --se ricevo START alto procedo verso il prossimo stato READ_COUNT(altrimenti di default rimango in IDLE)
				if i_start = '1' then        
					
					next_state <= READ_COUNT;
				
				end if ;

			
			when READ_COUNT =>    --leggo il count , cioè RAM(0) 
					
				next_state <= HOLD_COUNT;      

		    --I case soprastanti sono comuni a tutte le operazioni. Nelle prossime righe ognuno dei case si riferisce ad un OP.
			--OP = 00 incremento priorità. OP =01 rimozione testa. OP= 10 inserimento ordinato . OP = 11clear lista(non agisco sui dati, metto in others)
			
			when HOLD_COUNT =>
				
				case dp_op_reg is   
					
					when "00" =>        
						if mem_count = to_unsigned(0, 6) then       
							
							next_state <= WRITE_COUNT;
					
						else
							
							next_state <= INC_READ;
					
						end if;

					when "01" =>         
						if mem_count = to_unsigned(0, 6) then
							
							next_state <= WRITE_COUNT;
							
						else    
							
							next_state <= REMOVE_HEAD_READ;   
							
						end if;     

					when "10" =>
							
						if (dp_task_id_reg /= "000000") and (mem_count /= to_unsigned(63, 6)) then
							if mem_count = to_unsigned(0, 6) then
								next_state <= INSERT_WRITE_NEW;
							else       
								next_state <= INSERT_SCAN_READ;
							end if;
								
						else
							next_state <= WRITE_COUNT;
						end if;         

					when others =>       
						next_state <= WRITE_COUNT;
				end case;          

			-- Incremento priorità: read -> hold -> write sul task corrente.
			when INC_READ =>  
					
				next_state <= INC_HOLD;

			when INC_HOLD =>        
				next_state <= INC_WRITE;

			-- Fine loop incremento quando index raggiunge il count.
			when INC_WRITE =>        
				if dp_index_reg = dp_task_count_reg then
					next_state <= WRITE_COUNT;      
				else
					
					next_state <= INC_READ;
				end if;

			-- Rimozione testa. leggo RAM(1) per avere l'ID da usare.
			when REMOVE_HEAD_READ =>            
				next_state <= REMOVE_HEAD_HOLD;

			-- se c'era un solo elemento in lista non serve shift, altrimenti traslazione a sinistra.
			when REMOVE_HEAD_HOLD =>      
							
				if dp_task_count_reg = to_unsigned(1, 6) then
					next_state <= WRITE_COUNT ;
				else
					next_state <= REMOVE_SHIFT_READ ;
				end if;

			-- Shift per remove. leggo elemento i, poi scrivo in i-1.
			when REMOVE_SHIFT_READ =>         
				next_state <= REMOVE_SHIFT_HOLD ;

			when REMOVE_SHIFT_HOLD =>
				next_state <= REMOVE_SHIFT_WRITE ;

			-- loop finché non viene spostato l'ultimo task valido.
			when REMOVE_SHIFT_WRITE =>
				if dp_index_reg = dp_task_count_reg then
					next_state <= WRITE_COUNT  ;
				else
					next_state <= REMOVE_SHIFT_READ ;
				end if;

			-- Inserimento: scansione per trovare la prima priorità peggiore.
			when INSERT_SCAN_READ =>
				next_state <= INSERT_SCAN_HOLD ;      

			-- Se trovata priorità maggiore numericamente si apre lo shift a destra;
			-- se arrivo in fondo, il nuovo task va in coda.
							
			when INSERT_SCAN_HOLD =>     
				if unsigned(i_mem_data(1 downto 0)) > unsigned(dp_task_priority_reg) then
					
					next_state <= INSERT_SHIFT_READ;
				elsif dp_index_reg = dp_task_count_reg then
					
					next_state <= INSERT_WRITE_NEW ; 
				else
					next_state <= INSERT_SCAN_READ ;
				end if ;

			when INSERT_SHIFT_READ =>
				next_state <= INSERT_SHIFT_HOLD ;

			when INSERT_SHIFT_HOLD =>
				next_state <= INSERT_SHIFT_WRITE;  

			when INSERT_SHIFT_WRITE =>
				if dp_index_reg = dp_insert_pos_reg then 
					next_state <= INSERT_WRITE_NEW ;
				else
					next_state <= INSERT_SHIFT_READ ;
				end if  ;

			when INSERT_WRITE_NEW =>
					
				next_state <= WRITE_COUNT  ;

			when WRITE_COUNT =>                     
							
				next_state <= COMPLETE;

			when COMPLETE =>
					
				next_state <= DONE;

			when DONE =>                 
				if i_start = '0' then
					next_state <= IDLE ;
				end if;

			when others =>
				next_state <= IDLE  ;
		end case ;
			
	end process ;

	-- Decodifica uscite del controller.
	-- state_code rappresenta il micro-comando inviato al datapath,
	-- mentre o_done implementa il protocollo START/DONE.
			
	process(current_state)
			
	begin
		o_done <= '0';
		state_code <= 0 ;

		case current_state is
			
			when RESET =>
				o_done <= '1' ;
				state_code <= 0 ;  
			when IDLE =>
				state_code <= 1  ;

			when READ_COUNT =>
				state_code <= 2 ;

			when HOLD_COUNT =>
				state_code <= 3;

			when INC_READ =>
				state_code <= 4 ;
			when INC_HOLD =>
				state_code <= 5;
			when INC_WRITE =>
				state_code <= 6;

			when REMOVE_HEAD_READ =>
				state_code <= 7 ;
            when REMOVE_HEAD_HOLD =>
				state_code <= 8 ;
			when REMOVE_SHIFT_READ =>
				state_code <= 9 ;
			when REMOVE_SHIFT_HOLD =>
				state_code <= 10;
			when REMOVE_SHIFT_WRITE =>
				state_code <= 11;

			when INSERT_SCAN_READ =>
				state_code <= 12 ;
			when INSERT_SCAN_HOLD =>
			-- quando index torna alla insert_pos calcolata termino lo shift
				state_code <= 13;
			when INSERT_SHIFT_READ =>
				state_code <= 14;
			when INSERT_SHIFT_HOLD =>
				state_code <= 15;
			when INSERT_SHIFT_WRITE =>
				state_code <= 16;

			-- Scrittura del nuovo task nella posizione definitiva.
			when INSERT_WRITE_NEW =>
				state_code <= 17 ;

			when WRITE_COUNT =>
			-- Aggiorno RAM(0) con il nuovo numero task.
				state_code <= 18;

            -- Stato ponte per chiudere pulitamente l'operazione.
			when COMPLETE =>
				state_code <= 19 ;
           

            -- DONE resta alto finché START non torna a 0.
			when DONE =>
				o_done <= '1';
				state_code <= 20 ;
			
		end case;
	end process;
end Behavioral;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;  
use IEEE.NUMERIC_STD.ALL;  

-- Datapath: memorizza i registri di lavoro e genera i segnali verso RAM.
-- Il suo comportamento è guidato dal codice stato proveniente dal controller.
entity datapath is
	
	port (
		i_clk               : in std_logic;
		i_rst               : in std_logic;
		i_start             : in std_logic;
		i_task_id           : in std_logic_vector(5 downto 0);
		i_task_priority     : in std_logic_vector(1 downto 0);
		i_op                : in std_logic_vector(1 downto 0);
		i_state_code        : in integer range 0 to 31;
		i_mem_data          : in std_logic_vector(7 downto 0);
		o_task_id           : out std_logic_vector(5 downto 0);
		o_mem_addr          : out std_logic_vector(15 downto 0);
		o_mem_data          : out std_logic_vector(7 downto 0);
		o_mem_we            : out std_logic;
		o_mem_en            : out std_logic;
		o_op_reg            : out std_logic_vector(1 downto 0);
		o_task_id_reg       : out std_logic_vector(5 downto 0);
		o_task_priority_reg : out std_logic_vector(1 downto 0);
		o_task_count_reg    : out unsigned(5 downto 0);
		o_index_reg         : out unsigned(5 downto 0);
		o_insert_pos_reg    : out unsigned(5 downto 0)
	);
	
end datapath;

architecture Behavioral of datapath is
	
	-- Registri latched dagli ingressi quando parte un'operazione.
	signal op_reg   : std_logic_vector(1 downto 0) := (others => '0');
	signal task_id_reg  : std_logic_vector(5 downto 0) := (others => '0');
	signal task_priority_reg : std_logic_vector(1 downto 0) := (others => '0') ;
	signal out_task_id_reg   : std_logic_vector(5 downto 0) := (others => '0');     

	-- Registri operativi per scansione lista, shift e buffering dato RAM.
	signal task_count_reg : unsigned(5 downto 0) := (others => '0');
	signal index_reg   : unsigned(5 downto 0) := (others => '0');
	signal insert_pos_reg  : unsigned(5 downto 0) := (others => '0');
	signal data_reg  : std_logic_vector(7 downto 0) := (others => '0');
begin
	
	-- per mostrare all'esterno i registri interni del datapath.   
	o_task_id <= out_task_id_reg; 
	o_op_reg <=  op_reg;
	o_task_id_reg <=  task_id_reg ;
	o_task_priority_reg <= task_priority_reg ;
	o_task_count_reg <=  task_count_reg;
	o_index_reg <= index_reg ;
	o_insert_pos_reg <= insert_pos_reg ;

	-- Logica combinatoria per gestione RAM
	process(i_state_code, task_count_reg, index_reg, insert_pos_reg, data_reg, task_id_reg, task_priority_reg)
		
	begin
		o_mem_en  <= '0';
		o_mem_we  <= '0';
		o_mem_addr <= (others => '0');
		o_mem_data <= (others => '0');

		case i_state_code is
			
			-- RESET: forza RAM(0)=0, quindi lista vuota dopo reset.
			when 0 =>
				o_mem_en  <= '1';
				o_mem_we  <= '1';
				o_mem_addr <= (others => '0');
				o_mem_data <= (others => '0');

			-- READ_COUNT: richiesta lettura del contatore task.
			when 2 =>   
				o_mem_en <= '1';
				o_mem_addr <= ( others => '0') ;

			-- INC_READ: legge il task in posizione index_reg.
			when 4 =>
				o_mem_en <= '1' ;
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg );

			-- INC_WRITE: riscrive con priorità incrementata e saturazione a 3.
			when 6 =>
				o_mem_en <= '1';
				o_mem_we <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg)  ;

				if data_reg(1 downto 0) /= "11" then     
					
					o_mem_data <= data_reg(7 downto 2) & std_logic_vector(unsigned(data_reg(1 downto 0)) + 1 ) ;
				else
					o_mem_data <= data_reg;
				end if ;

			-- REMOVE_HEAD_READ legge il primo task (RAM(1))
			when 7 =>  
				o_mem_en <= '1';
				o_mem_addr <= ( 15 downto 6 => '0') & std_logic_vector ( to_unsigned(1,6) )  ;

			-- REMOVE_SHIFT_READ legge l'elemento da spostare a sinistra
			when 9 =>
				o_mem_en <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector( index_reg)  ;

			-- REMOVE_SHIFT_WRITE scrive in index-1 il dato letto al ciclo prima
			when 11 =>
				o_mem_en <= '1' ;
				o_mem_we <= '1' ;
				o_mem_addr <= (  15 downto 6 => '0') & std_logic_vector(index_reg - to_unsigned(1, 6) ) ;
				o_mem_data <= data_reg ;

			-- INSERT_SCAN_READ scansiona i task per trovare punto inserimento
			when 12 =>
				o_mem_en   <= '1' ;
				o_mem_addr <= ( 15 downto 6 => '0' ) & std_logic_vector( index_reg) ;

			-- INSERT_SHIFT_READ: legge task da spostare a destra.
			when 14 =>
				o_mem_en <= '1' ;
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg) ;

			-- INSERT_SHIFT_WRITE: scrive il task in index+1.
			when 16 =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg + to_unsigned(1, 6));
				o_mem_data <= data_reg;

			-- INSERT_WRITE_NEW: salva il nuovo task in insert_pos.
			when 17 =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(insert_pos_reg);
				o_mem_data <= task_id_reg & task_priority_reg;

			-- WRITE_COUNT: aggiorna RAM(0) col numero task corrente.
			when 18 =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (others => '0');
				o_mem_data <= (7 downto 6 => '0') & std_logic_vector(task_count_reg);

			when others =>
				null;
		end case;
	end process;

	-- Logica sequenziale del datapath.
	-- Aggiorna i registri interni sul clock in base al codice stato corrente.
	process(i_clk, i_rst)
		variable mem_count : unsigned(5 downto 0);
	begin
		-- Reset asincrono completo di tutti i registri.
		if i_rst = '1' then
			op_reg            <= (others => '0');
			task_id_reg       <= (others => '0');
			task_priority_reg <= (others => '0');
			out_task_id_reg   <= (others => '0');
			task_count_reg    <= (others => '0');
			index_reg         <= (others => '0');
			insert_pos_reg    <= (others => '0');
			data_reg          <= (others => '0');

		elsif rising_edge(i_clk) then

			-- posso avere al massimo 63 task in coda
			mem_count := unsigned(i_mem_data(5 downto 0));
			if i_mem_data(7 downto 6) /= "00" then
				mem_count :=to_unsigned(63,6);
			end if;

			case i_state_code is
				-- stato reset: azzero i registri
				when 0 =>
					index_reg <= (others => '0');
					out_task_id_reg <= (others => '0');
					task_count_reg <= (others => '0');
					data_reg <= (others => '0');
					insert_pos_reg <= (others => '0');

				-- acquisizione ingressi all'inizio dell'operazione
				when 1 =>
					if i_start = '1' then
						op_reg <= i_op;
						task_id_reg <= i_task_id;
						task_priority_reg <= i_task_priority;
						out_task_id_reg <= (others => '0');
					end if;
				
				-- 3 corrisponde a HOLD_COUNT
				when 3 =>
					task_count_reg <= mem_count;

					case op_reg is
						-- metto index_reg a 1
						when "00" =>
							if mem_count /= to_unsigned(0,6) then
								index_reg <= to_unsigned(1,6);
							end if;

						when "01" =>
							if mem_count = to_unsigned(0, 6) then
								out_task_id_reg <= (others => '0');
							end if;

						-- inizializzazione indici/posizione in base all'operazione.
						when "10"=>
							if (task_id_reg/="000000") and (mem_count/=to_unsigned(63, 6)) then
								if mem_count = to_unsigned(0,6) then 
									insert_pos_reg <= to_unsigned(1,6);  
								else
									insert_pos_reg <= mem_count +  to_unsigned(1,6); 
									index_reg <= to_unsigned(1,6);  
								end if;
							end if; 

						when others => task_count_reg<=(others => '0');   

					end case;

				-- salvo dato letto (per fase di incremento priorita)
				when 5 =>  data_reg <= i_mem_data;

				-- index_reg+1 durante loop
				when 6=> 
					if index_reg /= task_count_reg then 
						index_reg <= index_reg+to_unsigned(1, 6); 
					end if; 

				-- da qui OP REMOVE:
				when 8 =>    -- REMOVE_HEAD_HOLD
					out_task_id_reg <= i_mem_data(7 downto 2); 
					if task_count_reg = to_unsigned(1,6) then
						task_count_reg <= (others=>'0');
					else
						index_reg <= to_unsigned(2, 6);
					end if;

				-- campiono il dato letto per shift in remove 
				when 10 =>   data_reg <= i_mem_data;

				-- fine shift remove: decrementa count, altrimenti continua ad avanzare
				when 11 =>  
					if index_reg = task_count_reg then
						task_count_reg <= task_count_reg-to_unsigned(1, 6);
					else 
						index_reg <= index_reg + to_unsigned(1, 6);
					end if;

				-- DA QUI OP INSERT
				
				when 13 =>
					if unsigned(i_mem_data(1 downto 0)) > unsigned(task_priority_reg) then
						insert_pos_reg <= index_reg;
						index_reg      <= task_count_reg;
					elsif index_reg /= task_count_reg then
						index_reg <= index_reg + to_unsigned(1, 6);
					end if;

				-- Campionamento dato durante lo shift a destra per insert.
				when 15 => data_reg <= i_mem_data;

				-- torna indietro fino alla insert_pos (per poi scriverci)
				when 16 =>
					if index_reg /= insert_pos_reg then 
						index_reg <= index_reg-to_unsigned(1, 6);
					end if;

				-- Dopo scrittura nuovo task, aumenta il conteggio: 
				when 17 =>   task_count_reg <= task_count_reg+to_unsigned(1, 6);

				when others =>
					null; 
			end case;
		end if; 

	end process;
end Behavioral; 





