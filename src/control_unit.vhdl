-- ============================================================================
-- Control Unit Module (Microprogrammed Control)
-- Author: Alexander Christhian
-- Kode Aslab: AX
-- Date: July 31, 2025
-- Description: Unit kontrol mikroprogram yang mengimplementasikan FSM dan
--              menjalankan mikroprogram dari ROM untuk mengontrol datapath
-- ============================================================================

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rtos_package.ALL;

entity control_unit is
    Port (
        clk                 : in  std_logic;
        rst                 : in  std_logic;
        start               : in  std_logic;
        
        -- Command Input
        command_in          : in  std_logic_vector(COMMAND_WIDTH-1 downto 0);
        task_id_in          : in  std_logic_vector(TASK_ID_WIDTH-1 downto 0);
        priority_in         : in  std_logic_vector(PRIORITY_WIDTH-1 downto 0);
        
        -- Status dari Datapath
        task_found          : in  std_logic;
        tcb_full            : in  std_logic;
        arbiter_valid       : in  std_logic;
        
        -- Control Signals ke Datapath
        tcb_read_enable     : out std_logic;
        tcb_write_enable    : out std_logic;
        tcb_addr_sel        : out std_logic_vector(1 downto 0);
        arbiter_enable      : out std_logic;
        result_latch_enable : out std_logic;
        operation_sel       : out std_logic_vector(COMMAND_WIDTH-1 downto 0);
        
        -- Output Status
        done                : out std_logic;
        error               : out std_logic
    );
end control_unit;

architecture Behavioral of control_unit is
    
    -- FSM States (menggunakan Microprogramming approach)
    type control_state_type is (
        IDLE,
        FETCH_MICROCODE,
        EXECUTE_MICRO_OP,
        WAIT_COMPLETION,
        DONE_STATE,
        ERROR_STATE
    );
    
    signal current_state, next_state : control_state_type;
    
    -- Microprogram Counter (µPC)
    signal micro_pc : std_logic_vector(MICROCODE_ADDR_WIDTH-1 downto 0);
    signal next_micro_pc : std_logic_vector(MICROCODE_ADDR_WIDTH-1 downto 0);
    
    -- Microcode ROM
    signal microcode_rom : microcode_rom_type := init_microcode_rom;
    signal current_microinstruction : microcode_signals;
    
    -- Internal registers
    signal current_command : std_logic_vector(COMMAND_WIDTH-1 downto 0);
    signal operation_counter : unsigned(3 downto 0);
    signal max_operations : unsigned(3 downto 0);
    
    -- Command to Microcode Address Mapping
    function command_to_microcode_addr(cmd : std_logic_vector(COMMAND_WIDTH-1 downto 0)) return std_logic_vector is
    begin
        case cmd is
            when CMD_SCHEDULE_NEXT => return "0000";  -- Address 0
            when CMD_CREATE_TASK   => return "0100";  -- Address 4
            when CMD_BLOCK_TASK    => return "1000";  -- Address 8
            when CMD_UNBLOCK_TASK  => return "1100";  -- Address 12
            when others            => return "0000";  -- Default to NOP
        end case;
    end function;
    
begin
    
    -- Microcode ROM Access (Dataflow Style)
    current_microinstruction <= microcode_rom(to_integer(unsigned(micro_pc)));
    
    -- State Register Process
    STATE_REG_PROCESS: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                current_state <= IDLE;
                micro_pc <= (others => '0');
                current_command <= (others => '0');
                operation_counter <= (others => '0');
            else
                current_state <= next_state;
                micro_pc <= next_micro_pc;
                
                if current_state = IDLE and start = '1' then
                    current_command <= command_in;
                    operation_counter <= (others => '0');
                end if;
                
                if current_state = EXECUTE_MICRO_OP then
                    operation_counter <= operation_counter + 1;
                end if;
            end if;
        end if;
    end process STATE_REG_PROCESS;
    
    -- FSM Next State Logic (Behavioral Style)
    FSM_NEXT_STATE_LOGIC: process(current_state, start, command_in, task_found, tcb_full, 
                                 arbiter_valid, operation_counter, current_microinstruction)
    begin
        -- Default assignments
        next_state <= current_state;
        next_micro_pc <= micro_pc;
        
        case current_state is
            when IDLE =>
                if start = '1' then
                    case command_in is
                        when CMD_SCHEDULE_NEXT | CMD_CREATE_TASK | CMD_BLOCK_TASK | CMD_UNBLOCK_TASK =>
                            next_state <= FETCH_MICROCODE;
                            next_micro_pc <= command_to_microcode_addr(command_in);
                        when others =>
                            next_state <= ERROR_STATE;
                    end case;
                end if;
                
            when FETCH_MICROCODE =>
                next_state <= EXECUTE_MICRO_OP;
                
            when EXECUTE_MICRO_OP =>
                -- Execute current microinstruction
                case current_microinstruction.branch_condition is
                    when "00" => -- No branch, go to next microinstruction
                        next_micro_pc <= current_microinstruction.next_micropc;
                        if current_microinstruction.next_micropc = "0000" then
                            -- Return to address 0 means operation is complete
                            next_state <= DONE_STATE;
                        else
                            next_state <= WAIT_COMPLETION;
                        end if;
                        
                    when "01" => -- Branch if task found
                        if task_found = '1' or arbiter_valid = '1' then
                            next_micro_pc <= current_microinstruction.next_micropc;
                            next_state <= WAIT_COMPLETION;
                        else
                            next_state <= ERROR_STATE;
                        end if;
                        
                    when "10" => -- Branch if task not found or TCB full  
                        if (current_command = CMD_CREATE_TASK and tcb_full = '1') then
                            -- TCB is full, cannot create new task
                            next_state <= ERROR_STATE;
                        elsif (current_command = CMD_CREATE_TASK and task_found = '0') then
                            -- Slot is available, proceed with creation
                            next_micro_pc <= current_microinstruction.next_micropc;
                            next_state <= WAIT_COMPLETION;
                        elsif (current_command /= CMD_CREATE_TASK and task_found = '0') then
                            -- Task not found for block/unblock operations
                            next_state <= ERROR_STATE;
                        else
                            -- Default case: continue with microcode
                            next_micro_pc <= current_microinstruction.next_micropc;
                            next_state <= WAIT_COMPLETION;
                        end if;
                        
                    when others =>
                        next_state <= ERROR_STATE;
                end case;
                
            when WAIT_COMPLETION =>
                -- Wait for one clock cycle then continue
                next_state <= FETCH_MICROCODE;
                
            when DONE_STATE =>
                if start = '0' then
                    next_state <= IDLE;
                    next_micro_pc <= (others => '0');
                end if;
                
            when ERROR_STATE =>
                if start = '0' then
                    next_state <= IDLE;
                    next_micro_pc <= (others => '0');
                end if;
                
            when others =>
                next_state <= IDLE;
                
        end case;
    end process FSM_NEXT_STATE_LOGIC;
    
    -- Control Output Logic (Dataflow Style)
    CONTROL_OUTPUT_LOGIC: process(current_state, current_microinstruction, current_command)
    begin
        -- Default values
        tcb_read_enable <= '0';
        tcb_write_enable <= '0';
        tcb_addr_sel <= "00";
        arbiter_enable <= '0';
        result_latch_enable <= '0';
        operation_sel <= current_command;
        done <= '0';
        error <= '0';
        
        case current_state is
            when IDLE =>
                -- All outputs remain at default
                
            when EXECUTE_MICRO_OP =>
                -- Output current microinstruction control signals
                tcb_read_enable <= current_microinstruction.tcb_read_enable;
                tcb_write_enable <= current_microinstruction.tcb_write_enable;
                tcb_addr_sel <= current_microinstruction.tcb_addr_sel;
                arbiter_enable <= current_microinstruction.arbiter_enable;
                result_latch_enable <= current_microinstruction.result_latch_enable;
                
            when DONE_STATE =>
                done <= '1';
                
            when ERROR_STATE =>
                error <= '1';
                
            when others =>
                -- Keep default values
                
        end case;
    end process CONTROL_OUTPUT_LOGIC;
    
end Behavioral;
