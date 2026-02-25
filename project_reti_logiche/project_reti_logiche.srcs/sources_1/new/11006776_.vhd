

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
--use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity 10891378_ is
--        port (
          i_clck      : in std_logic;
          i_rst       : in std_logic;

          i_start            : in std_logic;
          i_task_id          : in std_logic_vector(5 downto 0);
          i_task_priority    : in std_logic_vector(1 downto 0);
          i_op               : in std_logic_vector(1 downto 0);

          o_done      : out std_logic;
          o_task_id   : out std_logic_vector(5 downto 0);

          o_mem_addr  : out std_logic_vector(15 downto 0);
          i_mem_data  : in std_logic_vector(7 downto 0);
          o_mem_data  : out std_logic_vector(7 downto 0);
          o_mem_we    : out std_logic;
          o_mem_en    : out std_logic;
          );
end 10891378_;

architecture Behavioral of 10891378_ is
          type state_type is(S0,S1,S2,S3,S4,S5,S6,S7,S8);
          signal current_state , next_state : state_type;


begin


end Behavioral;
