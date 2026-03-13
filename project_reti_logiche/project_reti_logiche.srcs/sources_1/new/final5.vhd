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
	component datapath is
		port (
			i_clk               : in std_logic;
			i_rst               : in std_logic;
			i_start             : in std_logic;
			i_task_id           : in std_logic_vector(5 downto 0);
			i_task_priority     : in std_logic_vector(1 downto 0);
			i_op                : in std_logic_vector(1 downto 0);
			i_state_code        : in std_logic_vector(4 downto 0);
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

	type STATE_TYPE is (
		RESET,
		IDLE,
		READ_COUNT,
		HOLD_COUNT,
		INC_READ,
		INC_HOLD,
		INC_WRITE,
		REMOVE_HEAD_READ,
		REMOVE_HEAD_HOLD,
		REMOVE_SHIFT_READ,
		REMOVE_SHIFT_HOLD,
		REMOVE_SHIFT_WRITE,
		INSERT_SCAN_READ,
		INSERT_SCAN_HOLD,
		INSERT_SHIFT_READ,
		INSERT_SHIFT_HOLD,
		INSERT_SHIFT_WRITE,
		INSERT_WRITE_NEW,
		WRITE_COUNT,
		COMPLETE,
		DONE
	);

	signal cur_state, next_state : STATE_TYPE := RESET;
	signal state_code            : std_logic_vector(4 downto 0) := "00000";

	signal dp_op_reg             : std_logic_vector(1 downto 0);
	signal dp_task_id_reg        : std_logic_vector(5 downto 0);
	signal dp_task_priority_reg  : std_logic_vector(1 downto 0);
	signal dp_task_count_reg     : unsigned(5 downto 0);
	signal dp_index_reg          : unsigned(5 downto 0);
	signal dp_insert_pos_reg     : unsigned(5 downto 0);
begin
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

	process(i_clk, i_rst)
	begin
		if i_rst = '1' then
			cur_state <= RESET;
		elsif rising_edge(i_clk) then
			cur_state <= next_state;
		end if;
	end process;

	process(
		cur_state,
		i_start,
		dp_op_reg,
		dp_task_id_reg,
		dp_task_priority_reg,
		dp_task_count_reg,
		dp_index_reg,
		dp_insert_pos_reg,
		i_mem_data
	)
		variable mem_count : unsigned(5 downto 0);
	begin
		mem_count := unsigned(i_mem_data(5 downto 0));
		if i_mem_data(7 downto 6) /= "00" then
			mem_count := to_unsigned(63, 6);
		end if;

		next_state <= cur_state;
		case cur_state is
			when RESET =>
				next_state <= IDLE;

			when IDLE =>
				if i_start = '1' then
					next_state <= READ_COUNT;
				end if;

			when READ_COUNT =>
				next_state <= HOLD_COUNT;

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

			when INC_READ =>
				next_state <= INC_HOLD;

			when INC_HOLD =>
				next_state <= INC_WRITE;

			when INC_WRITE =>
				if dp_index_reg = dp_task_count_reg then
					next_state <= WRITE_COUNT;
				else
					next_state <= INC_READ;
				end if;

			when REMOVE_HEAD_READ =>
				next_state <= REMOVE_HEAD_HOLD;

			when REMOVE_HEAD_HOLD =>
				if dp_task_count_reg = to_unsigned(1, 6) then
					next_state <= WRITE_COUNT;
				else
					next_state <= REMOVE_SHIFT_READ;
				end if;

			when REMOVE_SHIFT_READ =>
				next_state <= REMOVE_SHIFT_HOLD;

			when REMOVE_SHIFT_HOLD =>
				next_state <= REMOVE_SHIFT_WRITE;

			when REMOVE_SHIFT_WRITE =>
				if dp_index_reg = dp_task_count_reg then
					next_state <= WRITE_COUNT;
				else
					next_state <= REMOVE_SHIFT_READ;
				end if;

			when INSERT_SCAN_READ =>
				next_state <= INSERT_SCAN_HOLD;

			when INSERT_SCAN_HOLD =>
				if unsigned(i_mem_data(1 downto 0)) > unsigned(dp_task_priority_reg) then
					next_state <= INSERT_SHIFT_READ;
				elsif dp_index_reg = dp_task_count_reg then
					next_state <= INSERT_WRITE_NEW;
				else
					next_state <= INSERT_SCAN_READ;
				end if;

			when INSERT_SHIFT_READ =>
				next_state <= INSERT_SHIFT_HOLD;

			when INSERT_SHIFT_HOLD =>
				next_state <= INSERT_SHIFT_WRITE;

			when INSERT_SHIFT_WRITE =>
				if dp_index_reg = dp_insert_pos_reg then
					next_state <= INSERT_WRITE_NEW;
				else
					next_state <= INSERT_SHIFT_READ;
				end if;

			when INSERT_WRITE_NEW =>
				next_state <= WRITE_COUNT;

			when WRITE_COUNT =>
				next_state <= COMPLETE;

			when COMPLETE =>
				next_state <= DONE;

			when DONE =>
				if i_start = '0' then
					next_state <= IDLE;
				end if;

			when others =>
				next_state <= IDLE;
		end case;
	end process;

	process(cur_state)
	begin
		o_done <= '0';
		state_code <= "00000";

		case cur_state is
			when RESET =>
				o_done <= '1';
				state_code <= "00000";
			when IDLE =>
				state_code <= "00001";
			when READ_COUNT =>
				state_code <= "00010";
			when HOLD_COUNT =>
				state_code <= "00011";
			when INC_READ =>
				state_code <= "00100";
			when INC_HOLD =>
				state_code <= "00101";
			when INC_WRITE =>
				state_code <= "00110";
			when REMOVE_HEAD_READ =>
				state_code <= "00111";
			when REMOVE_HEAD_HOLD =>
				state_code <= "01000";
			when REMOVE_SHIFT_READ =>
				state_code <= "01001";
			when REMOVE_SHIFT_HOLD =>
				state_code <= "01010";
			when REMOVE_SHIFT_WRITE =>
				state_code <= "01011";
			when INSERT_SCAN_READ =>
				state_code <= "01100";
			when INSERT_SCAN_HOLD =>
				state_code <= "01101";
			when INSERT_SHIFT_READ =>
				state_code <= "01110";
			when INSERT_SHIFT_HOLD =>
				state_code <= "01111";
			when INSERT_SHIFT_WRITE =>
				state_code <= "10000";
			when INSERT_WRITE_NEW =>
				state_code <= "10001";
			when WRITE_COUNT =>
				state_code <= "10010";
			when COMPLETE =>
				state_code <= "10011";
			when DONE =>
				o_done <= '1';
				state_code <= "10100";
		end case;
	end process;
end Behavioral;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity datapath is
	port (
		i_clk               : in std_logic;
		i_rst               : in std_logic;
		i_start             : in std_logic;
		i_task_id           : in std_logic_vector(5 downto 0);
		i_task_priority     : in std_logic_vector(1 downto 0);
		i_op                : in std_logic_vector(1 downto 0);
		i_state_code        : in std_logic_vector(4 downto 0);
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

architecture Behavioral_DP of datapath is
	signal op_reg            : std_logic_vector(1 downto 0) := (others => '0');
	signal task_id_reg       : std_logic_vector(5 downto 0) := (others => '0');
	signal task_priority_reg : std_logic_vector(1 downto 0) := (others => '0');
	signal out_task_id_reg   : std_logic_vector(5 downto 0) := (others => '0');

	signal task_count_reg    : unsigned(5 downto 0) := (others => '0');
	signal index_reg         : unsigned(5 downto 0) := (others => '0');
	signal insert_pos_reg    : unsigned(5 downto 0) := (others => '0');
	signal data_reg          : std_logic_vector(7 downto 0) := (others => '0');
begin
	o_task_id <= out_task_id_reg;
	o_op_reg <= op_reg;
	o_task_id_reg <= task_id_reg;
	o_task_priority_reg <= task_priority_reg;
	o_task_count_reg <= task_count_reg;
	o_index_reg <= index_reg;
	o_insert_pos_reg <= insert_pos_reg;

	process(i_state_code, task_count_reg, index_reg, insert_pos_reg, data_reg, task_id_reg, task_priority_reg)
	begin
		o_mem_en   <= '0';
		o_mem_we   <= '0';
		o_mem_addr <= (others => '0');
		o_mem_data <= (others => '0');

		case i_state_code is
			when "00000" =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (others => '0');
				o_mem_data <= (others => '0');

			when "00010" =>
				o_mem_en   <= '1';
				o_mem_addr <= (others => '0');

			when "00100" =>
				o_mem_en   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);

			when "00110" =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);
				if data_reg(1 downto 0) /= "11" then
					o_mem_data <= data_reg(7 downto 2) & std_logic_vector(unsigned(data_reg(1 downto 0)) + 1);
				else
					o_mem_data <= data_reg;
				end if;

			when "00111" =>
				o_mem_en   <= '1';
				o_mem_addr <= x"0001";

			when "01001" =>
				o_mem_en   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);

			when "01011" =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg - to_unsigned(1, 6));
				o_mem_data <= data_reg;

			when "01100" =>
				o_mem_en   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);

			when "01110" =>
				o_mem_en   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);

			when "10000" =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg + to_unsigned(1, 6));
				o_mem_data <= data_reg;

			when "10001" =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(insert_pos_reg);
				o_mem_data <= task_id_reg & task_priority_reg;

			when "10010" =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (others => '0');
				o_mem_data <= std_logic_vector(resize(task_count_reg, 8));

			when others =>
				null;
		end case;
	end process;

	process(i_clk, i_rst)
		variable mem_count : unsigned(5 downto 0);
	begin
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
			mem_count := unsigned(i_mem_data(5 downto 0));
			if i_mem_data(7 downto 6) /= "00" then
				mem_count := to_unsigned(63, 6);
			end if;

			case i_state_code is
				when "00000" =>
					out_task_id_reg <= (others => '0');
					task_count_reg  <= (others => '0');
					index_reg       <= (others => '0');
					insert_pos_reg  <= (others => '0');
					data_reg        <= (others => '0');

				when "00001" =>
					if i_start = '1' then
						op_reg            <= i_op;
						task_id_reg       <= i_task_id;
						task_priority_reg <= i_task_priority;
						out_task_id_reg   <= (others => '0');
					end if;

				when "00011" =>
					task_count_reg <= mem_count;

					case op_reg is
						when "00" =>
							if mem_count /= to_unsigned(0, 6) then
								index_reg <= to_unsigned(1, 6);
							end if;

						when "01" =>
							if mem_count = to_unsigned(0, 6) then
								out_task_id_reg <= (others => '0');
							end if;

						when "10" =>
							if (task_id_reg /= "000000") and (mem_count /= to_unsigned(63, 6)) then
								if mem_count = to_unsigned(0, 6) then
									insert_pos_reg <= to_unsigned(1, 6);
								else
									insert_pos_reg <= mem_count + to_unsigned(1, 6);
									index_reg      <= to_unsigned(1, 6);
								end if;
							end if;

						when others =>
							task_count_reg <= (others => '0');
					end case;

				when "00101" =>
					data_reg <= i_mem_data;

				when "00110" =>
					if index_reg /= task_count_reg then
						index_reg <= index_reg + to_unsigned(1, 6);
					end if;

				when "01000" =>
					out_task_id_reg <= i_mem_data(7 downto 2);
					if task_count_reg = to_unsigned(1, 6) then
						task_count_reg <= (others => '0');
					else
						index_reg <= to_unsigned(2, 6);
					end if;

				when "01010" =>
					data_reg <= i_mem_data;

				when "01011" =>
					if index_reg = task_count_reg then
						task_count_reg <= task_count_reg - to_unsigned(1, 6);
					else
						index_reg <= index_reg + to_unsigned(1, 6);
					end if;

				when "01101" =>
					if unsigned(i_mem_data(1 downto 0)) > unsigned(task_priority_reg) then
						insert_pos_reg <= index_reg;
						index_reg      <= task_count_reg;
					elsif index_reg /= task_count_reg then
						index_reg <= index_reg + to_unsigned(1, 6);
					end if;

				when "01111" =>
					data_reg <= i_mem_data;

				when "10000" =>
					if index_reg /= insert_pos_reg then
						index_reg <= index_reg - to_unsigned(1, 6);
					end if;

				when "10001" =>
					task_count_reg <= task_count_reg + to_unsigned(1, 6);

				when others =>
					null;
			end case;
		end if;
	end process;
end Behavioral_DP;