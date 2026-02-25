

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
          type state_type is (S0,S1,S2,S3,S4);
          signal current_state , next_state : state_type;

          signal mem_addr  : unsigned(15 downto 0);
          signal data_temp : std_logic_vector(7 downto 0);


begin

          o_mem_addr <= std_logic_vector(mem_addr);
          o_mem_data <= data_temp;

          process(i_clck , i_rst)
          begin
                    if i_rst = '1' then
                              
                              current_state <= S0;
                              o_done = '1';
                              o_mem_we = '1';
                              o_mem_en = '1';

                              --manca mettere mem_addr tutto a 0 e data_temp tutto a 0


                    elseif rising_edge(i_clck) then

                              current_state <= next_state;

                              case current_state is

                                  when S0 =>




                                  when S1 =>




                                  when S2 =>



                                       
                                   when S3 =>

                                       case i_op is

                                            when "00" =>




                                            when "01" =>




                                             when "10" =>




                                             when "11" =>




                                              when others =>
                                                 
                                                  null;

                                        end case;
                                                       


                                       
                                     when S4 =>




                                     when others =>
                                                  
                                         null;


                               end case;
                                        
                                        
                 
                              
                              


end Behavioral;
