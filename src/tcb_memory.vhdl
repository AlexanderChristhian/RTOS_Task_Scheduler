-- ============================================================================
-- TCB Memory Module
-- Author: Alexander Christhian
-- Kode Aslab: AX
-- Date: July 31, 2025
-- Description: Block RAM untuk menyimpan Task Control Blocks (TCB)
--              Implementasi menggunakan Behavioral Style dengan inferensi BRAM
-- ============================================================================

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rtos_package.ALL;

entity tcb_memory is
    Port (
        clk             : in  std_logic;
        rst             : in  std_logic;
        
        -- Read/Write Control
        read_enable     : in  std_logic;
        write_enable    : in  std_logic;
        
        -- Address and Data
        address         : in  std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        data_in         : in  tcb_record;
        data_out        : out tcb_record;
        
        -- Debugging: Output semua TCB untuk scheduler arbiter
        all_tcb_out     : out tcb_array_type
    );
end tcb_memory;

architecture Behavioral of tcb_memory is
    
    -- Internal TCB Memory Array (akan diinfer sebagai BRAM oleh synthesizer)
    signal tcb_memory_array : tcb_array_type := (others => (
        task_id => (others => '0'),
        state => TASK_INVALID,
        priority => (others => '0'),
        valid => '0'
    ));
    
    -- Internal signals untuk address dan data latching
    signal addr_reg : integer range 0 to MAX_TASKS-1;
    
begin
    
    -- Convert address to integer
    addr_reg <= to_integer(unsigned(address)) when to_integer(unsigned(address)) < MAX_TASKS else 0;
    
    -- Main Memory Process (Behavioral Style dengan Clock)
    memory_process : process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                -- Reset: Clear all TCBs
                for i in 0 to MAX_TASKS-1 loop
                    tcb_memory_array(i).task_id <= (others => '0');
                    tcb_memory_array(i).state <= TASK_INVALID;
                    tcb_memory_array(i).priority <= (others => '0');
                    tcb_memory_array(i).valid <= '0';
                end loop;
                data_out.task_id <= (others => '0');
                data_out.state <= TASK_INVALID;
                data_out.priority <= (others => '0');
                data_out.valid <= '0';
            else
                -- Write Operation
                if write_enable = '1' then
                    tcb_memory_array(addr_reg) <= data_in;
                end if;
                
                -- Read Operation - FIXED: Always provide valid output when addressed
                -- This ensures tcb_data_out is stable during read-modify-write operations
                data_out <= tcb_memory_array(addr_reg);
            end if;
        end if;
    end process memory_process;
    
    -- Continuous output of all TCBs for scheduler arbiter (Dataflow Style)
    all_tcb_out <= tcb_memory_array;
    
end Behavioral;
