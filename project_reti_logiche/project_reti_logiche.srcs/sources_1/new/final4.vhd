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
	constant MAX_TASKS   : integer := 63;
	constant MAX_TASKS_U : unsigned(5 downto 0) := to_unsigned(MAX_TASKS, 6);
	constant ONE_U       : unsigned(5 downto 0) := to_unsigned(1, 6);
	constant TWO_U       : unsigned(5 downto 0) := to_unsigned(2, 6);
	constant ZERO_U      : unsigned(5 downto 0) := to_unsigned(0, 6);

	type state_type is (
		S_RESET,
		S_IDLE,
		S_READ_COUNT,
		S_LATCH_COUNT,
		S_INC_READ,
		S_INC_LATCH,
		S_INC_WRITE,
		S_REMOVE_HEAD_READ,
		S_REMOVE_HEAD_LATCH,
		S_REMOVE_SHIFT_READ,
		S_REMOVE_SHIFT_LATCH,
		S_REMOVE_SHIFT_WRITE,
		S_INSERT_SCAN_READ,
		S_INSERT_SCAN_LATCH,
		S_INSERT_SHIFT_READ,
		S_INSERT_SHIFT_LATCH,
		S_INSERT_SHIFT_WRITE,
		S_INSERT_WRITE_NEW,
		S_WRITE_COUNT,
		S_COMPLETE,
		S_DONE
	);

	function clamp_count(data : std_logic_vector(7 downto 0)) return unsigned is
	begin
		if data(7 downto 6) /= "00" then
			return MAX_TASKS_U;
		end if;
		return unsigned(data(5 downto 0));
	end function;

	function inc_priority(task_word : std_logic_vector(7 downto 0)) return std_logic_vector is
		variable next_word : std_logic_vector(7 downto 0);
	begin
		next_word := task_word;
		if next_word(1 downto 0) /= "11" then
			next_word(1 downto 0) := std_logic_vector(unsigned(next_word(1 downto 0)) + 1);
		end if;
		return next_word;
	end function;

	signal current_state     : state_type := S_RESET;
	signal next_state        : state_type := S_RESET;
	signal op_reg            : std_logic_vector(1 downto 0) := (others => '0');
	signal task_id_reg       : std_logic_vector(5 downto 0) := (others => '0');
	signal task_priority_reg : std_logic_vector(1 downto 0) := (others => '0');
	signal out_task_id_reg   : std_logic_vector(5 downto 0) := (others => '0');

	signal task_count_reg    : unsigned(5 downto 0) := (others => '0');
	signal index_reg         : unsigned(5 downto 0) := (others => '0');
	signal insert_pos_reg    : unsigned(5 downto 0) := (others => '0');
	signal data_reg          : std_logic_vector(7 downto 0) := (others => '0');

	attribute fsm_encoding : string;
	attribute fsm_encoding of current_state : signal is "sequential";

begin
	o_task_id <= out_task_id_reg;

	delta : process(current_state)
	begin
		o_done <= '0';
		case current_state is
			when S_RESET =>
				o_done <= '1';
			when S_DONE =>
				o_done <= '1';
			when others =>
				null;
		end case;
	end process;

	lambda : process(
		current_state,
		i_start,
		op_reg,
		task_id_reg,
		task_priority_reg,
		task_count_reg,
		index_reg,
		insert_pos_reg,
		i_mem_data
	)
		variable mem_count : unsigned(5 downto 0);
	begin
		mem_count := clamp_count(i_mem_data);
		next_state <= current_state;

		case current_state is
			when S_RESET =>
				next_state <= S_IDLE;

			when S_IDLE =>
				if i_start = '1' then
					next_state <= S_READ_COUNT;
				end if;

			when S_READ_COUNT =>
				next_state <= S_LATCH_COUNT;

			when S_LATCH_COUNT =>
				case op_reg is
					when "00" =>
						if mem_count = ZERO_U then
							next_state <= S_WRITE_COUNT;
						else
							next_state <= S_INC_READ;
						end if;

					when "01" =>
						if mem_count = ZERO_U then
							next_state <= S_WRITE_COUNT;
						else
							next_state <= S_REMOVE_HEAD_READ;
						end if;

					when "10" =>
						if (task_id_reg /= "000000") and (mem_count /= MAX_TASKS_U) then
							if mem_count = ZERO_U then
								next_state <= S_INSERT_WRITE_NEW;
							else
								next_state <= S_INSERT_SCAN_READ;
							end if;
						else
							next_state <= S_WRITE_COUNT;
						end if;

					when others =>
						next_state <= S_WRITE_COUNT;
				end case;

			when S_INC_READ =>
				next_state <= S_INC_LATCH;

			when S_INC_LATCH =>
				next_state <= S_INC_WRITE;

			when S_INC_WRITE =>
				if index_reg = task_count_reg then
					next_state <= S_WRITE_COUNT;
				else
					next_state <= S_INC_READ;
				end if;

			when S_REMOVE_HEAD_READ =>
				next_state <= S_REMOVE_HEAD_LATCH;

			when S_REMOVE_HEAD_LATCH =>
				if task_count_reg = ONE_U then
					next_state <= S_WRITE_COUNT;
				else
					next_state <= S_REMOVE_SHIFT_READ;
				end if;

			when S_REMOVE_SHIFT_READ =>
				next_state <= S_REMOVE_SHIFT_LATCH;

			when S_REMOVE_SHIFT_LATCH =>
				next_state <= S_REMOVE_SHIFT_WRITE;

			when S_REMOVE_SHIFT_WRITE =>
				if index_reg = task_count_reg then
					next_state <= S_WRITE_COUNT;
				else
					next_state <= S_REMOVE_SHIFT_READ;
				end if;

			when S_INSERT_SCAN_READ =>
				next_state <= S_INSERT_SCAN_LATCH;

			when S_INSERT_SCAN_LATCH =>
				if unsigned(i_mem_data(1 downto 0)) > unsigned(task_priority_reg) then
					next_state <= S_INSERT_SHIFT_READ;
				elsif index_reg = task_count_reg then
					next_state <= S_INSERT_WRITE_NEW;
				else
					next_state <= S_INSERT_SCAN_READ;
				end if;

			when S_INSERT_SHIFT_READ =>
				next_state <= S_INSERT_SHIFT_LATCH;

			when S_INSERT_SHIFT_LATCH =>
				next_state <= S_INSERT_SHIFT_WRITE;

			when S_INSERT_SHIFT_WRITE =>
				if index_reg = insert_pos_reg then
					next_state <= S_INSERT_WRITE_NEW;
				else
					next_state <= S_INSERT_SHIFT_READ;
				end if;

			when S_INSERT_WRITE_NEW =>
				next_state <= S_WRITE_COUNT;

			when S_WRITE_COUNT =>
				next_state <= S_COMPLETE;

			when S_COMPLETE =>
				next_state <= S_DONE;

			when S_DONE =>
				if i_start = '0' then
					next_state <= S_IDLE;
				end if;

			when others =>
				next_state <= S_IDLE;
		end case;
	end process;

	mem_control : process(current_state, task_count_reg, index_reg, insert_pos_reg, data_reg, task_id_reg, task_priority_reg)
	begin
		o_mem_en   <= '0';
		o_mem_we   <= '0';
		o_mem_addr <= (others => '0');
		o_mem_data <= (others => '0');

		case current_state is
			when S_RESET =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (others => '0');
				o_mem_data <= (others => '0');

			when S_READ_COUNT =>
				o_mem_en   <= '1';
				o_mem_addr <= (others => '0');

			when S_INC_READ =>
				o_mem_en   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);

			when S_INC_WRITE =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);
				o_mem_data <= inc_priority(data_reg);

			when S_REMOVE_HEAD_READ =>
				o_mem_en   <= '1';
				o_mem_addr <= x"0001";

			when S_REMOVE_SHIFT_READ =>
				o_mem_en   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);

			when S_REMOVE_SHIFT_WRITE =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg - ONE_U);
				o_mem_data <= data_reg;

			when S_INSERT_SCAN_READ =>
				o_mem_en   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);

			when S_INSERT_SHIFT_READ =>
				o_mem_en   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg);

			when S_INSERT_SHIFT_WRITE =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(index_reg + ONE_U);
				o_mem_data <= data_reg;

			when S_INSERT_WRITE_NEW =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (15 downto 6 => '0') & std_logic_vector(insert_pos_reg);
				o_mem_data <= task_id_reg & task_priority_reg;

			when S_WRITE_COUNT =>
				o_mem_en   <= '1';
				o_mem_we   <= '1';
				o_mem_addr <= (others => '0');
				o_mem_data <= std_logic_vector(resize(task_count_reg, 8));

			when others =>
				null;
		end case;
	end process;

	state_register : process(i_clk, i_rst)
		variable mem_count : unsigned(5 downto 0);
	begin
		if i_rst = '1' then
			current_state     <= S_RESET;
			op_reg            <= (others => '0');
			task_id_reg       <= (others => '0');
			task_priority_reg <= (others => '0');
			out_task_id_reg   <= (others => '0');
			task_count_reg    <= (others => '0');
			index_reg         <= (others => '0');
			insert_pos_reg    <= (others => '0');
			data_reg          <= (others => '0');
		elsif rising_edge(i_clk) then
			current_state <= next_state;
			mem_count := clamp_count(i_mem_data);

			case current_state is
				when S_RESET =>
					out_task_id_reg <= (others => '0');
					task_count_reg  <= (others => '0');
					index_reg       <= (others => '0');
					insert_pos_reg  <= (others => '0');
					data_reg        <= (others => '0');

				when S_IDLE =>
					if i_start = '1' then
						op_reg            <= i_op;
						task_id_reg       <= i_task_id;
						task_priority_reg <= i_task_priority;
						out_task_id_reg   <= (others => '0');
					end if;

				when S_LATCH_COUNT =>
					task_count_reg <= mem_count;

					case op_reg is
						when "00" =>
							if mem_count /= ZERO_U then
								index_reg <= ONE_U;
							end if;

						when "01" =>
							if mem_count = ZERO_U then
								out_task_id_reg <= (others => '0');
							end if;

						when "10" =>
							if (task_id_reg /= "000000") and (mem_count /= MAX_TASKS_U) then
								if mem_count = ZERO_U then
									insert_pos_reg <= ONE_U;
								else
									insert_pos_reg <= mem_count + ONE_U;
									index_reg      <= ONE_U;
								end if;
							end if;

						when others =>
							task_count_reg <= (others => '0');
					end case;

				when S_INC_LATCH =>
					data_reg <= i_mem_data;

				when S_INC_WRITE =>
					if index_reg /= task_count_reg then
						index_reg <= index_reg + ONE_U;
					end if;

				when S_REMOVE_HEAD_LATCH =>
					out_task_id_reg <= i_mem_data(7 downto 2);

					if task_count_reg = ONE_U then
						task_count_reg <= (others => '0');
					else
						index_reg <= TWO_U;
					end if;

				when S_REMOVE_SHIFT_LATCH =>
					data_reg <= i_mem_data;

				when S_REMOVE_SHIFT_WRITE =>
					if index_reg = task_count_reg then
						task_count_reg <= task_count_reg - ONE_U;
					else
						index_reg <= index_reg + ONE_U;
					end if;

				when S_INSERT_SCAN_LATCH =>
					if unsigned(i_mem_data(1 downto 0)) > unsigned(task_priority_reg) then
						insert_pos_reg <= index_reg;
						index_reg      <= task_count_reg;
					elsif index_reg /= task_count_reg then
						index_reg <= index_reg + ONE_U;
					end if;

				when S_INSERT_SHIFT_LATCH =>
					data_reg <= i_mem_data;

				when S_INSERT_SHIFT_WRITE =>
					if index_reg /= insert_pos_reg then
						index_reg <= index_reg - ONE_U;
					end if;

				when S_INSERT_WRITE_NEW =>
					task_count_reg <= task_count_reg + ONE_U;

				when others =>
					null;
			end case;
		end if;
	end process;

end Behavioral;
